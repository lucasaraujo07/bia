# Revisado a partir de terraform plan -generate-config-out (2026-12-20).
# Regra geral: lifecycle ignore_changes em tags até a marcação ser aprovada (decisoes.md D6).
# revoke_rules_on_delete, proxy_protocol_v2, lambda_multi_value_headers_enabled e wait_for_steady_state
# são atributos só do Terraform, que ficam null no import: ignorá-los evita update sem efeito na AWS.

locals {
  # SGs fora do escopo do lab, referenciados pelas regras do bia-db
  sg_bia_dev = "sg-017145f35438ef578"
  sg_bia_web = "sg-056c60f651b2f3a58"
  # Prefix list usada na regra "acesso vindo do CDN"
  pl_cdn = "pl-3b927c52"
}

# ----------------------------------------------------------------- Security groups
# Sem blocos inline ingress/egress: as regras são recursos aws_vpc_security_group_*_rule.

resource "aws_security_group" "alb" {
  name        = "bia-alb"
  description = "Acesso do Bia ALB"
  vpc_id      = var.vpc_id

  lifecycle {
    ignore_changes = [tags, revoke_rules_on_delete]
  }
}

resource "aws_security_group" "ec2" {
  name        = "bia-ec2"
  description = "Acesso do Bia EC2"
  vpc_id      = var.vpc_id

  lifecycle {
    ignore_changes = [tags, revoke_rules_on_delete]
  }
}

# Compartilhado com a bia-dev: qualquer mudança aqui afeta os labs dela.
resource "aws_security_group" "db" {
  name        = "bia-db"
  description = "acesso do bia db"
  vpc_id      = var.vpc_id

  lifecycle {
    ignore_changes = [tags, revoke_rules_on_delete]
  }
}

# --- bia-alb
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  security_group_id = aws_security_group.alb.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_https_cdn" {
  security_group_id = aws_security_group.alb.id
  description       = "acesso vindo do CDN"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  prefix_list_id    = local.pl_cdn

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_egress_rule" "alb_to_ec2" {
  security_group_id            = aws_security_group.alb.id
  description                  = "acesso para bia-ec2"
  ip_protocol                  = "tcp"
  from_port                    = 0
  to_port                      = 65535
  referenced_security_group_id = aws_security_group.ec2.id

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_egress_rule" "alb_https" {
  security_group_id = aws_security_group.alb.id
  description       = "liberar geral"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"

  lifecycle {
    ignore_changes = [tags]
  }
}

# --- bia-ec2
resource "aws_vpc_security_group_ingress_rule" "ec2_from_alb" {
  security_group_id            = aws_security_group.ec2.id
  ip_protocol                  = "tcp"
  from_port                    = 0
  to_port                      = 65535
  referenced_security_group_id = aws_security_group.alb.id

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_egress_rule" "ec2_all" {
  security_group_id = aws_security_group.ec2.id
  description       = "Acesso do Bia ALB"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"

  lifecycle {
    ignore_changes = [tags]
  }
}

# --- bia-db
resource "aws_vpc_security_group_ingress_rule" "db_from_dev" {
  security_group_id            = aws_security_group.db.id
  description                  = "acesso vindo de bia-dev"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = local.sg_bia_dev

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_ec2" {
  security_group_id            = aws_security_group.db.id
  description                  = "Acesso do BIA EC2"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.ec2.id

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_web" {
  security_group_id            = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = local.sg_bia_web

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_egress_rule" "db_all" {
  security_group_id = aws_security_group.db.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"

  lifecycle {
    ignore_changes = [tags]
  }
}

# ----------------------------------------------------------------- ALB

resource "aws_lb" "bia" {
  name                       = "bia-alb"
  internal                   = false
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = ["subnet-01b63f396f937e05b", "subnet-0c947c10bc1107c3b"] # us-east-1a / us-east-1b
  idle_timeout               = 60
  client_keep_alive          = 3600
  enable_deletion_protection = false
  enable_http2               = true
  drop_invalid_header_fields = false
  desync_mitigation_mode     = "defensive"
  xff_header_processing_mode = "append"

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_lb_target_group" "a" {
  name                 = "tg-bia-a"
  port                 = 80
  protocol             = "HTTP"
  target_type          = "instance"
  vpc_id               = var.vpc_id
  deregistration_delay = "30"

  health_check {
    enabled             = true
    path                = "/api/versao"
    matcher             = "200"
    port                = "traffic-port"
    protocol            = "HTTP"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 5
    unhealthy_threshold = 2
  }

  lifecycle {
    ignore_changes = [tags, lambda_multi_value_headers_enabled, proxy_protocol_v2]
  }
}

resource "aws_lb_target_group" "b" {
  name                 = "tg-bia-b"
  port                 = 80
  protocol             = "HTTP"
  target_type          = "instance"
  vpc_id               = var.vpc_id
  deregistration_delay = "30"

  health_check {
    enabled             = true
    path                = "/api/versao"
    matcher             = "200"
    port                = "traffic-port"
    protocol            = "HTTP"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 5
    unhealthy_threshold = 2
  }

  lifecycle {
    ignore_changes = [tags, lambda_multi_value_headers_enabled, proxy_protocol_v2]
  }
}

# HTTP:80 encaminha fixo para tg-bia-b; não é gerenciado pelo blue/green (decisoes.md D5).
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.bia.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.b.arn
    forward {
      target_group {
        arn    = aws_lb_target_group.b.arn
        weight = 1
      }
    }
  }

  lifecycle {
    ignore_changes = [tags]
  }
}

# HTTPS:443: a default action é a regra de PRODUÇÃO do blue/green.
# Os pesos são trocados pelo ECS a cada deploy, por isso default_action é ignorado.
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.bia.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09"
  certificate_arn   = var.certificate_arn

  default_action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.a.arn
        weight = 0
      }
      target_group {
        arn    = aws_lb_target_group.b.arn
        weight = 100
      }
    }
  }

  lifecycle {
    ignore_changes = [default_action, tags]
  }
}

# Regra de TESTE do blue/green; pesos trocados pelo ECS.
resource "aws_lb_listener_rule" "test" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 1

  action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.a.arn
        weight = 0
      }
      target_group {
        arn    = aws_lb_target_group.b.arn
        weight = 100
      }
    }
  }

  condition {
    host_header {
      values = [var.test_host_header]
    }
  }

  lifecycle {
    ignore_changes = [action, tags]
  }
}

# ----------------------------------------------------------------- ECS service

resource "aws_ecs_service" "bia" {
  name                               = "service-bia-alb-bg"
  cluster                            = data.aws_ecs_cluster.this.arn
  task_definition                    = "${var.task_definition_family}:${data.aws_ecs_task_definition.bia.revision}"
  launch_type                        = "EC2"
  scheduling_strategy                = "REPLICA"
  desired_count                      = 0
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200
  availability_zone_rebalancing      = "DISABLED"
  enable_ecs_managed_tags            = true
  propagate_tags                     = "NONE"
  health_check_grace_period_seconds  = 0

  deployment_controller {
    type = "ECS"
  }

  deployment_configuration {
    strategy             = "BLUE_GREEN"
    bake_time_in_minutes = "3"
  }

  deployment_circuit_breaker {
    enable   = false
    rollback = false
  }

  load_balancer {
    container_name   = "bia"
    container_port   = 8080
    target_group_arn = aws_lb_target_group.a.arn

    advanced_configuration {
      alternate_target_group_arn = aws_lb_target_group.b.arn
      production_listener_rule   = var.production_listener_rule_arn
      test_listener_rule         = aws_lb_listener_rule.test.arn
      role_arn                   = var.blue_green_role_arn
    }
  }

  ordered_placement_strategy {
    type  = "spread"
    field = "attribute:ecs.availability-zone"
  }

  ordered_placement_strategy {
    type  = "spread"
    field = "instanceId"
  }

  lifecycle {
    # Operados pelo ECS/pipeline a cada deploy (decisoes.md D3 e D6)
    ignore_changes = [task_definition, desired_count, load_balancer, tags, wait_for_steady_state]
  }
}
