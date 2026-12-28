provider "aws" {
  region = var.region

  # Desligado por padrão: com default_tags ativo, o plan marca update de tags em todos os
  # recursos importados. Ligar (aplicar_default_tags = true) é um apply N2. Ver decisoes.md D5.
  default_tags {
    tags = var.aplicar_default_tags ? {
      Projeto       = "bia"
      Lab           = "deployment-canary-com-rollback-via-alarme-cloudwatch"
      GerenciadoPor = "terraform"
    } : {}
  }
}
