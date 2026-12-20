# Recursos da stack CloudFormation Infra-ECS-Cluster-cluster-bia-alb-ff935a86:
# referenciados, nunca importados (dois donos = drift garantido). Ver decisoes.md D2.
data "aws_ecs_cluster" "this" {
  cluster_name = var.cluster_name
}

data "aws_autoscaling_group" "ecs" {
  name = var.asg_name
}

# Task definition: revisões criadas pelo pipeline e com DB_PWD em texto puro
# no environment. Só referenciada, para não gravar a senha em arquivo. Ver decisoes.md D3.
data "aws_ecs_task_definition" "bia" {
  task_definition = var.task_definition_family
}
