variable "region" {
  description = "Região AWS do lab"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Cluster ECS (só referenciado, decisoes.md D2)"
  type        = string
  default     = "cluster-bia-canary"
}

variable "task_definition_family" {
  description = "Família da task definition (só referenciada, decisoes.md D3)"
  type        = string
  default     = "task-def-bia-canary"
}

variable "ecs_alb_role_arn" {
  description = "Role usada pelo ECS para trocar os pesos no ALB (não importada, decisoes.md D4)"
  type        = string
  default     = "arn:aws:iam::926827998400:role/ECS-role-de5e7d81"
}

variable "vpc_id" {
  description = "VPC do lab"
  type        = string
  default     = "vpc-07f729b1f94dcf36a"
}

variable "subnet_ids" {
  description = "Subnets do ALB e das tasks: us-east-1b e us-east-1a. Devem ser as mesmas nos dois"
  type        = list(string)
  default     = ["subnet-01b63f396f937e05b", "subnet-0c947c10bc1107c3b"]
}

variable "certificate_arn" {
  description = "Certificado ACM do listener HTTPS (ARN público, não é segredo)"
  type        = string
  default     = "arn:aws:acm:us-east-1:926827998400:certificate/9fd17041-49e5-43ed-aabd-fcced49e3bd2"
}

variable "test_host_header" {
  description = "Host da regra de teste do canary"
  type        = string
  default     = "formacao-test.lucasaraujoesilva.com.br"
}

variable "production_listener_rule_arn" {
  description = "Regra de produção = regra default do listener HTTPS (o provider não expõe esse ARN)"
  type        = string
  default     = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener-rule/app/bia-alb/0a9353d96dae0a3a/543d02a6505b23d0/17938de041c26034"
}

variable "aplicar_default_tags" {
  description = "Liga as default_tags (Projeto/Lab/GerenciadoPor). true = apply N2 de marcação (decisoes.md D5)"
  type        = bool
  default     = false
}
