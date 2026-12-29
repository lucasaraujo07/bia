# Origem do cluster (console/CloudFormation) não comprovada: só referenciado. Ver decisoes.md D2.
data "aws_ecs_cluster" "this" {
  cluster_name = var.cluster_name
}

# DB_PWD está em texto puro no environment: não importar e NÃO expor
# container_definitions em output. Ver decisoes.md D3.
