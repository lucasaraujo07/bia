output "alb_dns_name" {
  description = "DNS público do ALB"
  value       = aws_lb.bia.dns_name
}

output "target_groups" {
  description = "Target groups alternados pelo canary"
  value = {
    blue  = aws_lb_target_group.blue.arn
    green = aws_lb_target_group.green.arn
  }
}

output "ecs_service" {
  description = "Serviço ECS do lab"
  value       = aws_ecs_service.bia.id
}
