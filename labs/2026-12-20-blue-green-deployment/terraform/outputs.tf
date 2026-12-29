output "alb_dns_name" {
  description = "DNS público do ALB"
  value       = aws_lb.bia.dns_name
}

output "listener_https_arn" {
  description = "Listener HTTPS (regra de produção = default)"
  value       = aws_lb_listener.https.arn
}

output "target_groups" {
  description = "Target groups do blue/green"
  value = {
    a = aws_lb_target_group.a.arn
    b = aws_lb_target_group.b.arn
  }
}

output "ecs_service" {
  description = "Serviço ECS do lab"
  value       = aws_ecs_service.bia.id
}

output "task_definition_atual" {
  description = "Revisão mais recente da família (referência; gerenciada pelo pipeline)"
  value       = "${var.task_definition_family}:${data.aws_ecs_task_definition.bia.revision}"
}

output "security_groups" {
  description = "SGs do lab"
  value = {
    alb = aws_security_group.alb.id
    ec2 = aws_security_group.ec2.id
    db  = aws_security_group.db.id
  }
}
