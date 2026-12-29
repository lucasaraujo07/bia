# --- Security groups ---------------------------------------------------------

resource "aws_security_group" "ec2" {
  name        = "docker-sqlserver"
  description = "Docker + SQL SErver"
  vpc_id      = var.vpc_id

  ingress {
    description = "Acesso Maquina Lucas"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.ssh_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "rds" {
  name        = "docker-sql-rds"
  description = "Acesso ao MSSQL no RDS"
  vpc_id      = var.vpc_id

  # Sem descrição na AWS; a rule pede "acesso vindo de docker-sqlserver" (decisoes.md, desvios)
  ingress {
    from_port       = 1433
    to_port         = 1433
    protocol        = "tcp"
    security_groups = [aws_security_group.ec2.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# --- EC2 com o SQL Server em container ---------------------------------------

resource "aws_instance" "sql_docker" {
  ami                    = "ami-03bb220679d2049ac" # al2023-ami-2023.12.20261219.0 x86_64
  instance_type          = "c7i-flex.large"
  subnet_id              = var.ec2_subnet_id
  key_name               = var.key_name
  iam_instance_profile   = var.ec2_instance_profile
  vpc_security_group_ids = [aws_security_group.ec2.id]
  ebs_optimized          = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 8
    iops                  = 3000
    throughput            = 125
    encrypted             = false
    delete_on_termination = true
  }

  tags = {
    Name = "sql-docker"
  }

  lifecycle {
    # user_data: difere do script do repo e não foi copiado, pois pode conter senha (decisoes.md D6).
    # associate_public_ip_address: vira false com a EC2 parada e forçaria recriação.
    ignore_changes = [user_data, user_data_base64, associate_public_ip_address]
  }
}

# --- RDS SQL Server com restore nativo a partir do S3 ------------------------

resource "aws_db_option_group" "backup_restore" {
  name                     = "backuprestoresqlserver"
  option_group_description = "Option Group para o processo de restore do SQL SErver"
  engine_name              = "sqlserver-ex"
  major_engine_version     = "15.00"

  option {
    option_name = "SQLSERVER_BACKUP_RESTORE"

    option_settings {
      name  = "IAM_ROLE_ARN"
      value = var.backup_restore_role_arn
    }
  }
}

resource "aws_db_instance" "sqlserver" {
  identifier     = "sqlserver-docker"
  engine         = "sqlserver-ex"
  engine_version = "15.00.4510.2.v1"
  license_model  = "license-included"
  instance_class = "db.t3.micro"
  username       = "admin" # senha fora do código (decisoes.md D6)

  allocated_storage = 20
  storage_type      = "gp2"
  storage_encrypted = true

  availability_zone      = "us-east-1b"
  db_subnet_group_name   = "default-${var.vpc_id}"
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = false

  option_group_name    = aws_db_option_group.backup_restore.name
  parameter_group_name = "default.sqlserver-ex-15.0"

  auto_minor_version_upgrade = false
  copy_tags_to_snapshot      = true
  backup_retention_period    = 0    # sem backup automático (decisoes.md, desvios)
  skip_final_snapshot        = true # um destroy apaga o banco sem snapshot
}
