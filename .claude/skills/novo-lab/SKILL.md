---
name: novo-lab
description: Cria a pasta de um novo lab da BIA (labs/AAAA-MM-DD-<nome>/) com README, desenho Mermaid, decisões e Terraform de import dos recursos reais. Pronto = terraform plan sem mudanças.
argument-hint: <nome-do-lab>
disable-model-invocation: true
---

# /novo-lab — novo lab da BIA

Lab pedido: **$ARGUMENTS**

Siga o roteiro abaixo **na ordem**. Cada etapa depende da anterior. Valem o protocolo de aprovação (CLAUDE.md seção 5) e as rules em `.kiro/rules/`.

## 0. Preparação

1. Se `$ARGUMENTS` vier vazio, pergunte o nome do lab e pare.
2. Normalize o nome para kebab-case, sem acentos (ex.: "ALB Blue Green" → `alb-blue-green`). Esse é o `<nome>`.
3. Data de hoje em America/Sao_Paulo: `TZ=America/Sao_Paulo date +%F`. Pasta: `labs/<data>-<nome>/`.
4. Se a pasta já existir, pare e pergunte. Nunca sobrescreva.
5. `git fetch && git status -sb`. Trabalhe numa branch `claude/lab-<nome>`. Criar a branch e os arquivos é **N1**: apresente o plano e aguarde APROVADO.

## 1. Evidência N0 dos recursos reais

Pergunte ao Lucas o cenário (1, 2 ou 3 da rule de infraestrutura) e quais recursos fazem parte do lab. Depois levante o que existe de fato, só com `describe`/`list`/`get`:

```bash
aws ecs list-clusters
aws ecs describe-clusters --clusters <cluster> --include TAGS
aws ecs list-services --cluster <cluster>
aws ecs describe-services --cluster <cluster> --services <service>
aws ecs describe-task-definition --task-definition <family>   # sem exibir secrets/env sensíveis
aws ecr describe-repositories
aws elbv2 describe-load-balancers; aws elbv2 describe-target-groups; aws elbv2 describe-listeners --load-balancer-arn <arn>
aws ec2 describe-security-groups --filters Name=group-name,Values=bia-*
aws ec2 describe-instances --filters Name=tag:Name,Values=<...>
aws autoscaling describe-auto-scaling-groups
aws rds describe-db-instances
```

- Anote ID/ARN de cada recurso. Eles serão os `id` dos blocos `import`.
- Se der AccessDenied, registre a lacuna e peça a evidência do console. **Nunca invente IDs.**
- Nunca leia segredos: `get-secret-value`, `--with-decryption`, `.env`, senhas no `compose.yml`.

## 2. Desenho Mermaid (`arquitetura.md`)

Siga `docs/claude/templates/DESENHO-ARQUITETURA.md`. Use um `flowchart` com VPC, subnets e AZ (só A e B), SGs com as regras entre eles, ALB, target group, cluster, serviço, tasks, ECR e RDS. Cada nó leva o nome **real** levantado na etapa 1. Apresente o desenho ao Lucas antes de seguir.

## 3. Terraform com import (`terraform/`)

Arquivos:

| Arquivo | Conteúdo |
|---|---|
| `versions.tf` | `terraform { required_version = ">= 1.5" }` (necessário para blocos `import`) e `required_providers { aws = { source = "hashicorp/aws", version = "~> 5.0" } }` |
| `providers.tf` | `provider "aws" { region = var.region  default_tags { tags = { Projeto = "bia", Lab = "<nome>", GerenciadoPor = "terraform" } } }` |
| `variables.tf` | `region` (default `us-east-1`) e o que for parametrizável, **sem valores sensíveis** |
| `imports.tf` | Um bloco `import { to = <tipo>.<nome>  id = "<id real>" }` por recurso da etapa 1 |
| `main.tf` | Recursos finais. Começa vazio e recebe o conteúdo revisado do `generated.tf` |
| `outputs.tf` | ARNs/IDs e DNS do ALB úteis ao lab |
| `terraform.tfvars.example` | Exemplo das variáveis com valores fictícios ou públicos. **Nunca** senha, token ou ARN de secret. O `terraform.tfvars` real é ignorado pelo git |

Passos (todos N0/N1, locais, sem alterar a AWS):

```bash
cd labs/<data>-<nome>/terraform
terraform init
terraform fmt && terraform validate
terraform plan -generate-config-out=generated.tf
```

- Revise o `generated.tf`: remova atributos computados ou conflitantes, troque literais por referências (`aws_security_group.x.id`), remova `tags` duplicadas com `default_tags` e mova o resultado para `main.tf`. Apague o `generated.tf`.
- Atenção: `default_tags` acrescenta `Lab`/`GerenciadoPor` a recursos que não têm essas tags. O plano mostra isso como update in-place. Duas saídas, com a escolha registrada em `decisoes.md`:
  - usar `lifecycle { ignore_changes = [tags, tags_all] }` até o Lucas aprovar a marcação;
  - aceitar o update de tags como um `apply` aprovado (N2).
- **Critério de pronto:** `terraform plan` mostra só imports, `0 to add, 0 to change, 0 to destroy` (ou somente tags, se a decisão acima foi aceitá-las). Mostre a saída real do plan.
- **`terraform apply` (inclusive o que só efetiva imports) é N2**, e `destroy` é N3. Nunca rode dentro desta skill sem plano aprovado. Nunca use `-auto-approve` fora do plano aprovado.
- O state local (`*.tfstate`) não é versionado. Registre no README onde ele está.

## 4. Documentação

**`README.md`** do lab (fonte de verdade dos nomes, ver CLAUDE.md 2.4):
- objetivo do lab, cenário (1/2/3) e data;
- tabela de recursos: tipo, nome real, ID/ARN e se é gerenciado pelo Terraform;
- estado (ativo/destruído), custo por hora aproximado e lembrete de desligar;
- como rodar: `terraform init/plan`, onde está o state, comandos N0 de verificação;
- links para `arquitetura.md`, `decisoes.md` e `rca/`.

**`decisoes.md`**: uma entrada por decisão (contexto → decisão → alternativas → consequências), no espírito de `docs/claude/templates/ADR.md`. Inclua a decisão sobre tags e qualquer desvio das rules.

## 5. Entrega

Mostre `git status -sb`, `git diff --stat` e a saída do `terraform plan`. Confira que nenhum `*.tfstate`, `.terraform/` ou `*.tfvars` real aparece. Commit, push e PR seguem o protocolo (N1/N2).
