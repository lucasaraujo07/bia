# Lab bia-alb-com-deployment-canary

| Campo | Valor |
|---|---|
| Data | 2026-12-27 |
| Cenário das rules | Nenhum dos três: ALB + Fargate (`awsvpc`) com canary nativo do ECS. O mais próximo é o 3, sem cache |
| Estado | **Ativo**: ALB, RDS e 2 tasks Fargate ligados |
| Versão no ar (2026-12-28, 13:57) | `task-def-bia-canary:6`, imagem `bia:f1564c2-b0a6272` |
| Continuação | [Rollback via alarme do CloudWatch](../2026-12-28-deployment-canary-com-rollback-via-alarme-cloudwatch/README.md): fonte de verdade atual |
| Custo aproximado | US$ 0,09/h (≈ US$ 63/mês): ALB, 2 tasks, 4 IPv4 públicos e RDS |

> **Lembrete:** ao encerrar, zerar o serviço (`desired-count 0`, N2) e parar o RDS (N2). O ALB cobra mesmo sem tasks.
> O RDS parado **religa sozinho após 7 dias**, como aconteceu em 25/12.

## Objetivo
Publicar a BIA em Fargate com `strategy: CANARY`: 20% do tráfego por 5 minutos, depois 100% e mais 3 minutos de bake.

| URL | Uso |
|---|---|
| https://formacao.lucasaraujoesilva.com.br | Produção (regra default do HTTPS) |
| https://formacao-test.lucasaraujoesilva.com.br | Teste do deploy (regra de prioridade 1) |

## Recursos (fonte de verdade dos nomes, ver CLAUDE.md 2.4)

| Tipo | Nome real | ID / ARN (resumido) | Terraform |
|---|---|---|---|
| Cluster ECS | `cluster-bia-canary` | `cluster/cluster-bia-canary` | data source (D2) |
| Serviço ECS | `service-bia-alb-canary` | `cluster-bia-canary/service-bia-alb-canary` | import |
| Task definition | `task-def-bia-canary` | container `Main`, porta 8080, 0,25 vCPU / 0,5 GB | só referenciada (D3) |
| ALB | `bia-alb` | `app/bia-alb/0a9353d96dae0a3a` | import |
| Target group | `tg-bia-blue` (tipo ip) | `6836eb9a32c4d91d` | import |
| Target group | `tb-bia-green` (tipo ip) | `ea4388d494b6c419` | import |
| Listener | HTTP:80 (redirect 301 para HTTPS) | `…/5b82b0eaf54b20ed` | import |
| Listener | HTTPS:443 (regra default = produção) | `…/543d02a6505b23d0` | import |
| Listener rule | teste, prioridade 1 | `…/5034e972a316d43c` | import |
| SG | `bia-alb` | `sg-0234c760a85142dd5` | import (+6 regras) |
| SG | `bia-fargate` | `sg-0b1b594a5a0591d29` | import (+2 regras) |
| SG | `bia-db` (compartilhado com a bia-dev) | `sg-0e29e351da44dc6b3` | import (+5 regras) |
| IAM role | `ECS-role-de5e7d81` | — | variável (D4) |
| Log group | `/ecs/task-def-bia-canary` (sem retenção) | — | fora do import (D4) |
| Alarme CloudWatch | `bia-alb-canary-5xx` | mais de 5 erros 5XX da aplicação por minuto | import |
| ECR / RDS | `bia` / `bia` | — | fora do escopo |

VPC `vpc-07f729b1f94dcf36a`; subnets `subnet-0c947c10bc1107c3b` (1a) e `subnet-01b63f396f937e05b` (1b).

> **Dono dos recursos:** `bia-alb` e `bia-db` também estão no Terraform de `labs/2026-12-20-blue-green-deployment`.
> Nenhum lab teve `apply`. **Só o de [28/12](../2026-12-28-deployment-canary-com-rollback-via-alarme-cloudwatch/README.md) deve ter; não rodar `apply` aqui.** Os ARNs de listener do lab anterior já não existem.

## Monitorar o deploy canary

```bash
# antes ou durante o deploy; só leitura, encerra sozinho no final
labs/2026-12-27-bia-alb-com-deployment-canary/scripts/medir-canary.sh        # padrão: até 30 min, 50 acessos por rodada
labs/2026-12-27-bia-alb-com-deployment-canary/scripts/medir-canary.sh 20 200 # 20 min, amostra maior
```

| Fase (`lifecycleStage` do ECS) | Produção | URL de teste |
|---|---|---|
| `SCALE_UP` | 100% atual | 100% atual |
| `TEST_TRAFFIC_SHIFT` | 100% atual | 100% nova |
| `PRODUCTION_TRAFFIC_SHIFT` | 20% nova por ~5 min, depois 100% | 100% nova |
| `BAKE_TIME` | 100% nova, por ~3 min | 100% nova |
| `CLEAN_UP` | 100% nova | 100% nova |

- Mostra a fase, os pesos do ALB e a divisão medida com acessos reais nas duas URLs, além de erros HTTP e rollback.
- Mede a cada 20 s e sempre que a fase muda. Para outro intervalo: `INTERVALO=10 .../medir-canary.sh`.
- Trilha: ✔ concluída, ▶ em andamento, ○ pendente, ✖ interrompida, – não observada (curta demais ou anterior ao início do script).
- A versão é reconhecida pelos arquivos JS/CSS da página. Se só o back-end mudar, o script avisa e valem os pesos do ALB.
- Com 50 acessos, os 20% variam de ~10% a ~30% por rodada.
- Código de saída: 0 concluído, 1 falhou ou voltou, 2 tempo esgotado, 3 erro de consulta.
- Testado com deploys simulados e na leitura de um deploy real já encerrado; falta acompanhar um deploy real completo.

Medição de 2026-12-27, 12:41 (400 acessos, todos 200): **78% / 22%**, com pesos 80/20 no ALB.

## Rollback automático por alarme
- O `bia-alb-canary-5xx` está vinculado ao serviço: em `ALARM` durante o deploy, o ECS volta para a versão anterior.
- O script acessa `/api/tarefas` na produção (20 por rodada, 2 por vez) e mostra 5XX, limite e estado do alarme. `N_API=0` desliga.
- Não reduzir o canary para menos de 5 min: o alarme levou ~3 min 40 s para disparar no teste.
- Teste de 2026-12-28: `ROLLBACK_SUCCESSFUL` ([registro](../../docs/mudancas/2026-12-28-rollback-automatico-canary.md)).
- **Não publicar `task-def-bia-canary:3` nem `:4`** (`bia:b0a51fc`): são a versão quebrada de propósito.

## Checklist antes do deploy
- Alarme `bia-alb-canary-5xx` em `OK`.
- SG do serviço: somente `bia-fargate`. Com o `default`, o deploy falha ([RCA](rca/2026-12-27-503-canary.md)).
- Subnets só 1a e 1b, as mesmas do ALB. Public IP ligado (não há NAT para baixar a imagem).
- Grace period: 60 s no serviço; o Terraform deste lab ainda diz 120 s.
- `RUN_MIGRATIONS=true` aplica migrations no RDS compartilhado.

## Como rodar o Terraform

```bash
cd labs/2026-12-27-bia-alb-com-deployment-canary/terraform
terraform init
terraform fmt -check && terraform validate
terraform plan        # em 2026-12-28: 24 to import, 0 to add, 1 to change (grace period), 0 to destroy
```

- **State:** local, em `terraform/terraform.tfstate` na bia-dev-claude. Não é versionado e só existirá após um `apply`.
- `apply`, mesmo só para efetivar imports, é **N2**; `destroy` é **N3**.

Verificação N0:
```bash
aws ecs list-service-deployments --cluster cluster-bia-canary --service service-bia-alb-canary --query "serviceDeployments[:3].[status,startedAt,finishedAt]" --output table
aws elbv2 describe-target-health --target-group-arn <arn-tg>
aws logs tail /ecs/task-def-bia-canary --since 15m
```

## Pendências
1. **Conexões do banco:** corrigido no ar em 2026-12-28 (`:6`), mas **pendente na `main`** (commit `f1564c2`). `api/models/index.js` criava um `new Sequelize()` por requisição.
2. **Senha do banco** em texto puro na task definition; a troca da senha do RDS segue pendente.
3. ~~Definir o dono de `bia-alb` e `bia-db` no Terraform~~: é o lab de 28/12.
4. Incluir a descrição padrão na regra `sgr-0fb00ba0d8a65469f` do `bia-db`.

## Documentos
- [arquitetura.md](arquitetura.md): topologia e fluxo do canary
- [decisoes.md](decisoes.md): D1 a D6
- [rca/2026-12-27-503-canary.md](rca/2026-12-27-503-canary.md): RCA do 503
- [historico.md](historico.md): conversa completa da sessão
