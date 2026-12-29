output "ec2_instance_id" {
  value = aws_instance.sql_docker.id
}

output "rds_endpoint" {
  description = "host:porta, acessível só a partir do SG docker-sqlserver"
  value       = aws_db_instance.sqlserver.endpoint
}

output "rds_arn" {
  value = aws_db_instance.sqlserver.arn
}

output "option_group_arn" {
  value = aws_db_option_group.backup_restore.arn
}

output "security_group_ids" {
  value = {
    ec2 = aws_security_group.ec2.id
    rds = aws_security_group.rds.id
  }
}
