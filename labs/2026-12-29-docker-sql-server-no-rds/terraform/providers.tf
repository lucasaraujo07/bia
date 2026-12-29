provider "aws" {
  region = var.region

  # Desligado por padrão: ligado, o plan marca update de tags nos recursos importados.
  # Ligar (aplicar_default_tags = true) é um apply N2. Ver decisoes.md D4.
  default_tags {
    tags = var.aplicar_default_tags ? {
      Projeto       = "bia"
      Lab           = "docker-sql-server-no-rds"
      GerenciadoPor = "terraform"
    } : {}
  }
}
