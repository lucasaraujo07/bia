terraform {
  # blocos import exigem >= 1.5
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # 6.x: mesma versão dos labs anteriores (decisoes.md D1)
      version = "~> 6.0"
    }
  }
}
