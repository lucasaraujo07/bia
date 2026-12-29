variable "region" {
  description = "Região AWS do lab"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Cluster ECS (criado pela stack CloudFormation do console; só referenciado)"
  type        = string
  default     = "cluster-bia-alb"
}

variable "asg_name" {
  description = "ASG do capacity provider (stack CloudFormation; só referenciado)"
  type        = string
  default     = "Infra-ECS-Cluster-cluster-bia-alb-ff935a86-ECSAutoScalingGroup-sTyBym5QDEi4"
}

variable "task_definition_family" {
  description = "Família da task definition (revisões criadas pelo pipeline; só referenciada, decisoes.md D3)"
  type        = string
  default     = "task-def-bia-alb"
}

variable "blue_green_role_arn" {
  description = "Role usada pelo ECS para trocar listener rules no blue/green. Sem iam:GetRole na instância: não importada (decisoes.md D4)"
  type        = string
  default     = "arn:aws:iam::926827998400:role/role-bia-blue-green-deployment"
}

variable "vpc_id" {
  description = "VPC do lab"
  type        = string
  default     = "vpc-07f729b1f94dcf36a"
}

variable "certificate_arn" {
  description = "Certificado ACM do listener HTTPS (ARN público, não é segredo)"
  type        = string
  default     = "arn:aws:acm:us-east-1:926827998400:certificate/9fd17041-49e5-43ed-aabd-fcced49e3bd2"
}

variable "test_host_header" {
  description = "Host da regra de teste do blue/green"
  type        = string
  default     = "formacao-test.lucasaraujoesilva.com.br"
}

variable "production_listener_rule_arn" {
  description = "Regra de produção do blue/green = regra default do listener HTTPS (o provider não expõe o ARN da regra default)"
  type        = string
  default     = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener-rule/app/bia-alb/0a9353d96dae0a3a/d7bd91cc5f200234/adeb77fdaa327496"
}

variable "aplicar_default_tags" {
  description = "Liga as default_tags (Projeto/Lab/GerenciadoPor). true = apply N2 de marcação (decisoes.md D6)"
  type        = bool
  default     = false
}
