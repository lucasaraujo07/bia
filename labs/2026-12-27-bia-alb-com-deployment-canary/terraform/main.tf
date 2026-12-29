# Estado real levantado em 2026-12-27. ignore_changes em tags até a marcação ser aprovada (decisoes.md D5).
# Atributos que só existem no Terraform (ex.: revoke_rules_on_delete) ficam null no import e são ignorados.

locals {
  # SGs fora do escopo do lab, referenciados pelas regras
  sg_bia_dev = "sg-017145f35438ef578"
  sg_bia_web = "sg-056c60f651b2f3a58"
  sg_bia_ec2 = "sg-06555757bc31fc926"
  # Prefix list da regra "acesso vindo do CDN"
  pl_cdn = "pl-3b927c52"
}

# ----------------------------------------------------------------- Security groups

resource "aws_security_group" "alb" {
  name        = "bia-alb"
  description = "Acesso do Bia ALB"
  vpc_id      = var.vpc_id

  lifecycle {
    ignore_changes = [tags, revoke_rules_on_delete]
  }
}

resource "aws_security_group" "fargate" {
  name        = "bia-fargate"
  description = "acesso do alb ao fargate"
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
  referenced_security_group_id = local.sg_bia_ec2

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

# Criada neste lab: sem ela o health check não chega às tasks.
resource "aws_vpc_security_group_egress_rule" "alb_to_fargate" {
  security_group_id            = aws_security_group.alb.id
  description                  = "acesso para bia-fargate"
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
  referenced_security_group_id = aws_security_group.fargate.id

  lifecycle {
    ignore_changes = [tags]
  }
}

# --- bia-fargate
resource "aws_vpc_security_group_ingress_rule" "fargate_from_alb" {
  security_group_id            = aws_security_group.fargate.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
  referenced_security_group_id = aws_security_group.alb.id

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_vpc_security_group_egress_rule" "fargate_all" {
  security_group_id = aws_security_group.fargate.id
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
  referenced_security_group_id = local.sg_bia_ec2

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

# Criada neste lab: causa raiz do 503 era a falta deste acesso.
resource "aws_vpc_security_group_ingress_rule" "db_from_fargate" {
  security_group_id            = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.fargate.id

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
  subnets                    = var.subnet_ids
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

resource "aws_lb_target_group" "blue" {
  name                 = "tg-bia-blue"
  port                 = 80
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = var.vpc_id
  deregistration_delay = "300"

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

resource "aws_lb_target_group" "green" {
  name                 = "tb-bia-green"
  port                 = 80
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = var.vpc_id
  deregistration_delay = "300"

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

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.bia.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      protocol    = "HTTPS"
      port        = "443"
      host        = "#{host}"
      path        = "/#{path}"
      query       = "#{query}"
      status_code = "HTTP_301"
    }
  }

  lifecycle {
    ignore_changes = [tags]
  }
}

# HTTPS:443: a default action é a regra de PRODUÇÃO. O ECS troca os pesos a cada deploy.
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
        arn    = aws_lb_target_group.blue.arn
        weight = 0
      }
      target_group {
        arn    = aws_lb_target_group.green.arn
        weight = 100
      }
    }
  }

  lifecycle {
    ignore_changes = [default_action, tags]
  }
}

# Regra de TESTE; pesos trocados pelo ECS.
resource "aws_lb_listener_rule" "test" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 1

  action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.blue.arn
        weight = 0
      }
      target_group {
        arn    = aws_lb_target_group.green.arn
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

# ----------------------------------------------------------------- ECS

resource "aws_ecs_service" "bia" {
  name                               = "service-bia-alb-canary"
  cluster                            = data.aws_ecs_cluster.this.arn
  task_definition                    = var.task_definition_family
  scheduling_strategy                = "REPLICA"
  platform_version                   = "LATEST"
  desired_count                      = 2
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200
  availability_zone_rebalancing      = "DISABLED"
  enable_ecs_managed_tags            = true
  propagate_tags                     = "NONE"
  health_check_grace_period_seconds  = 120

  capacity_provider_strategy {
    capacity_provider = "FARGATE"
    base              = 0
    weight            = 1
  }

  deployment_controller {
    type = "ECS"
  }

  deployment_configuration {
    strategy             = "CANARY"
    bake_time_in_minutes = "3"

    canary_configuration {
      canary_percent              = 20
      canary_bake_time_in_minutes = "5"
    }
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # Circuit breaker só vê task que não sobe; o alarme pega a que sobe saudável e responde 5XX
  alarms {
    enable      = true
    rollback    = true
    alarm_names = [aws_cloudwatch_metric_alarm.canary_5xx.alarm_name]
  }

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.fargate.id]
    assign_public_ip = true # sem NAT: necessário para baixar a imagem do ECR
  }

  load_balancer {
    container_name   = "Main"
    container_port   = 8080
    target_group_arn = aws_lb_target_group.blue.arn

    advanced_configuration {
      alternate_target_group_arn = aws_lb_target_group.green.arn
      production_listener_rule   = var.production_listener_rule_arn
      test_listener_rule         = aws_lb_listener_rule.test.arn
      role_arn                   = var.ecs_alb_role_arn
    }
  }

  lifecycle {
    # Operados pelo ECS/deploy (decisoes.md D3 e D5)
    ignore_changes = [task_definition, desired_count, load_balancer, tags, wait_for_steady_state]
  }
}

# Dispara o rollback do canary: mais de 5 erros 5XX da aplicação em 1 minuto.
# Usa Target_5XX porque o ELB_5XX (gerado pelo próprio ALB) tem ruído constante da internet.
resource "aws_cloudwatch_metric_alarm" "canary_5xx" {
  alarm_name          = "bia-alb-canary-5xx"
  alarm_description   = "Mais de 5 erros 5XX da aplicacao por minuto no bia-alb: dispara o rollback do canary"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  threshold           = 5
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.bia.arn_suffix
  }

  tags = {
    Projeto       = "bia"
    Ambiente      = "dev"
    Owner         = "lucas"
    GerenciadoPor = "claude-code"
  }
}
