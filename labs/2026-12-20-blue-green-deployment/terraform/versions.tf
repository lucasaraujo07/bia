terraform {
  # blocos import exigem >= 1.5
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # 6.x: necessário para o blue/green nativo do ECS (advanced_configuration).
      # Com ~> 5.0 o plan tentaria remover o blue/green do serviço (decisoes.md D1).
      version = "~> 6.0"
    }
  }
}
