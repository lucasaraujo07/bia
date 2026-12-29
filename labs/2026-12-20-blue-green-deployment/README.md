# Lab blue-green-deployment

| Campo | Valor |
|---|---|
| Data | 2026-12-20 |
| Cenário das rules | 2 (com ALB) + blue/green nativo do ECS |
| Estado | **Ativo parcialmente**: ALB ligado; ASG e serviço em 0; RDS parado |
| Custo aproximado | ALB + 2 IPv4 públicos ≈ US$ 0,03/h (≈ US$ 22/mês), mesmo sem tasks |

> **Lembrete:** ao fim do lab, avaliar remover o ALB (N3) ou aceitar o custo. O ASG em 0 não cobra EC2.

## Objetivo
Exercitar o deploy blue/green nativo do ECS (`strategy: BLUE_GREEN`) com dois target groups e troca automática da regra de produção no ALB.

## Recursos (fonte de verdade dos nomes, ver CLAUDE.md 2.4)

| Tipo | Nome real | ID / ARN (resumido) | Terraform |
|---|---|---|---|
| Cluster ECS | `cluster-bia-alb` | `cluster/cluster-bia-alb` | data source (CFN) |
| ASG | `Infra-ECS-Cluster-cluster-bia-alb-ff935a86-ECSAutoScalingGroup-sTyBym5QDEi4` | — | data source (CFN) |
| Serviço ECS | `service-bia-alb-bg` | `cluster-bia-alb/service-bia-alb-bg` | import |
| Task definition | `task-def-bia-alb` | rev. 27, imagem `bia:b0a6272` | data source (D3) |
| Repositório ECR | `bia` | — | fora do escopo |
| ALB | `bia-alb` | `app/bia-alb/0a9353d96dae0a3a` | import |
| Target group | `tg-bia-a` | `tg-bia-a/da231725d9499a2f` | import |
| Target group | `tg-bia-b` (produção hoje) | `tg-bia-b/45e95dfa0ec4c393` | import |
| Listener | HTTP:80 | `…/547315a3a4274c53` | import |
| Listener | HTTPS:443 (regra prod = default) | `…/d7bd91cc5f200234` | import |
| Listener rule | teste blue/green (prioridade 1) | `…/dc835fce0d98615c` | import |
| SG | `bia-alb` | `sg-0234c760a85142dd5` | import (+5 regras) |
| SG | `bia-ec2` | `sg-06555757bc31fc926` | import (+2 regras) |
| SG | `bia-db` (compartilhado com bia-dev) | `sg-0e29e351da44dc6b3` | import (+4 regras) |
| IAM role | `role-bia-blue-green-deployment` | — | variável (D4) |
| RDS | `bia` | — | fora do escopo (porteiro = bia-dev) |

VPC `vpc-07f729b1f94dcf36a`; subnets do ALB `subnet-01b63f396f937e05b` e `subnet-0c947c10bc1107c3b` (1a e 1b). DNS do ALB: `bia-alb-2045408609.us-east-1.elb.amazonaws.com`.

## Como rodar

```bash
cd labs/2026-12-20-blue-green-deployment/terraform
terraform init
terraform fmt -check && terraform validate
terraform plan        # critério de pronto: 21 to import, 0 to add, 0 to change, 0 to destroy
```

- **State:** local, em `terraform/terraform.tfstate` na bia-dev-claude. **Não é versionado** (`.gitignore`), e ainda não existe enquanto não houver um `apply`.
- `terraform apply`, inclusive o que só efetiva os imports, é **N2**; `destroy` é **N3**.
- O `generated.tf` é temporário e ignorado pelo git.
- `default_tags` vem desligado (`aplicar_default_tags = false`). Ligar faz um apply N2 de marcação (decisoes.md D6).
- Terraform 1.17.3 e provider aws v6.75.0 (lock em `.terraform.lock.hcl`, versionado).

Verificação N0:
```bash
aws ecs describe-services --cluster cluster-bia-alb --services service-bia-alb-bg --query "services[0].[status,desiredCount,runningCount,taskDefinition]"
aws elbv2 describe-rules --listener-arn <arn-https> --query "Rules[].[Priority,Actions[0].ForwardConfig.TargetGroups]"
aws elbv2 describe-target-health --target-group-arn <arn-tg>
```

## Documentos
- [arquitetura.md](arquitetura.md): topologia e fluxo do blue/green
- [decisoes.md](decisoes.md): D1 a D7
- `rca/`: RCAs do lab (via `/rca "<descrição>" 2026-12-20-blue-green-deployment`)
