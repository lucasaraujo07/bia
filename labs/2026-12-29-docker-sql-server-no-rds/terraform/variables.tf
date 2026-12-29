variable "region" {
  description = "Região AWS do lab"
  type        = string
  default     = "us-east-1"
}

variable "ssh_cidr" {
  description = "IP público (/32) liberado no SSH. Sem default: o repositório é público (decisoes.md D5)"
  type        = string

  validation {
    condition     = can(cidrhost(var.ssh_cidr, 0)) && endswith(var.ssh_cidr, "/32")
    error_message = "Informe um único IP em formato CIDR /32."
  }
}

variable "vpc_id" {
  description = "VPC default da conta"
  type        = string
  default     = "vpc-07f729b1f94dcf36a"
}

variable "ec2_subnet_id" {
  description = "Subnet da EC2 (us-east-1a)"
  type        = string
  default     = "subnet-0c947c10bc1107c3b"
}

variable "key_name" {
  description = "Key pair do SSH (só referenciado; a chave .pem nunca entra no repositório)"
  type        = string
  default     = "missao-cloud-ssh2"
}

variable "ec2_instance_profile" {
  description = "Instance profile da EC2 (não importado, decisoes.md D3)"
  type        = string
  default     = "role-acesso-full-S3"
}

variable "backup_restore_role_arn" {
  description = "Role usada pelo RDS para ler o .bak no S3 (não importada, decisoes.md D3)"
  type        = string
  default     = "arn:aws:iam::926827998400:role/role-option-group-rds-backup-restore"
}

variable "aplicar_default_tags" {
  description = "Liga as default_tags (Projeto/Lab/GerenciadoPor). true = apply N2 de marcação (decisoes.md D4)"
  type        = bool
  default     = false
}
