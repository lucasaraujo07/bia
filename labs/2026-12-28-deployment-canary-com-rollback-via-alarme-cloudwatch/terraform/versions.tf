terraform {
  # blocos import exigem >= 1.5
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # 6.x: necessário para o canary nativo do ECS (decisoes.md D1)
      version = "~> 6.0"
    }
  }
}
