# Plano de Mudança — Blue/Green nativo do ECS via CLI (bia-alb / cluster-bia-alb)

| Campo | Valor |
|---|---|
| Data | 2026-12-22 |
| Nível | N3 (listeners do ALB) |
| Solicitante | Lucas |
| Executor | Claude Code (após **APROVADO bia-alb**) |
| Janela | imediata |
| Status | **Executado** |

## 🔎 Contexto
Recriar o cenário de deploy blue/green nativo do ECS (`strategy: BLUE_GREEN`, bake time de 3 min) no `cluster-bia-alb`, atrás do `bia-alb`:

- produção: `https://formacao.lucasaraujoesilva.com.br`
- teste (green durante o deploy): `https://formacao-test.lucasaraujoesilva.com.br`

Decisão do Lucas: **CLI pura** agora; o IaC vem depois de validado na prática. Sucede o lab [2026-12-20-blue-green-deployment](../../labs/2026-12-20-blue-green-deployment/README.md), cujos listeners e serviço tinham sido apagados.

## 📋 Evidência do estado anterior (N0)
- `bia-alb` ativo com **0 listeners**; `tg-bia-a`/`tg-bia-b` existentes, mas sem LB associado.
- `service-bia-alb-bg` INACTIVE; `task-def-bia-alb-bg` inexistente.
- `task-def-bia-alb:26`: imagem `bia:7abb854`, bridge, cpu 512, memoryReservation 225.
- ASG do cluster em 0/0/0, com managed scaling ENABLED (target 100). RDS `bia` stopped.
- DNS: `formacao` e `formacao-test` resolvem para o ALB.

## 🛠️ Plano executado
| Passo | Comando (resumo) | Recurso | Resultado |
|---|---|---|---|
| 1 | `describe-task-definition :26` → `jq` → `register-task-definition --cli-input-json "$J"` (a senha nunca foi exibida nem gravada) | `task-def-bia-alb-bg:1` | ACTIVE |
| 2 | `elbv2 create-listener` HTTP:80, redirect 301 para 443 | listener `…/5b82b0eaf54b20ed` | ok |
| 3 | `elbv2 create-listener` HTTPS:443, cert `*.lucasaraujoesilva.com.br`, `ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09`, default fixed-response 404 | listener `…/543d02a6505b23d0` | ok |
| 4 | `elbv2 create-rule` prioridade 10, host `formacao.*` | regra de produção `…/625e099f9a90c367` | ok |
| 5 | `elbv2 create-rule` prioridade 5, host `formacao-test.*` | regra de teste `…/5034e972a316d43c` | ok |
| 6 | `autoscaling update-auto-scaling-group --max-size 2` | ASG `Infra-ECS-Cluster-cluster-bia-alb-…` | 2× t3.micro (1a, 1b) |
| 7 | `ecs create-service` BLUE_GREEN, bake 3, min 100/max 200, circuit breaker + rollback, TG primário `tg-bia-a` / alternativo `tg-bia-b`, role `role-bia-blue-green-deployment`, desired 2, spread por AZ e instanceId | `service-bia-alb-bg` | ACTIVE, 2/2 |
| 8 | `ecs update-service --force-new-deployment` | deploy de exercício | SUCCESSFUL |

Tags `Projeto=bia`, `Ambiente=dev`, `Owner=lucas` e `GerenciadoPor=claude-code` em todos os recursos criados.

## ⚠️ Risco e impacto
- Custo: ALB ≈ US$ 0,03/h (já existia) + 2× t3.micro ≈ US$ 0,021/h ≈ US$ 15/mês se ficar ligado.
- O max do ASG foi alterado fora da stack CloudFormation (drift, ver D2 do lab de 20/12).
- Cluster e ALB são compartilhados com a bia-dev.
- RDS parado: `/api/versao` responde; `/api/tarefas` falha até o RDS ser ligado.

## ↩️ Rollback
| Passo | Comando | Quando acionar |
|---|---|---|
| 1 | `aws ecs delete-service --cluster cluster-bia-alb --service service-bia-alb-bg --force` | fim do lab ou falha |
| 2 | `aws elbv2 delete-rule --rule-arn <prod>` e `<test>` | idem |
| 3 | `aws elbv2 delete-listener --listener-arn <443>` e `<80>` | idem |
| 4 | `aws ecs deregister-task-definition --task-definition task-def-bia-alb-bg:1` | idem |
| 5 | `aws autoscaling update-auto-scaling-group --auto-scaling-group-name <asg> --max-size 0` | idem (volta ao valor da stack) |
| 6 | Apagar a inline policy `bia-passrole-blue-green` da `role-acesso-ssm` (console) | se não for mais usar |

Durante um deploy, o rollback nativo volta o tráfego para o TG anterior (circuit breaker, ou `stop-service-deployment` com `--stop-type ROLLBACK`).

## ✅ Validação pós-mudança
```text
curl http://formacao…/api/versao            → 301 (redirect para HTTPS)
curl https://formacao…/api/versao           → 200 "Bia 4.3.0"
curl https://formacao-test…/api/versao      → 200 "Bia 4.3.0"
openssl s_client                            → CN=*.lucasaraujoesilva.com.br, notAfter=Jun 14 2027
describe-target-health                      → 2 targets healthy no TG de produção
list-service-deployments                    → SUCCESSFUL
```

## Aprovação
- [x] Lucas: **APROVADO bia-alb** (2026-12-22)

## Registro da execução

### Desvios do plano
1. **Passo 1:** `--cli-input-json file:///dev/stdin` falhou ("Invalid JSON received"). O JSON passou por variável do shell, ainda sem exibição nem arquivo.
2. **Passo 7:** `iam:PassRole` negado à `role-acesso-ssm`. A execução parou e o Lucas criou a inline policy `bia-passrole-blue-green` (PassRole só para `role-bia-blue-green-deployment`, com condição `iam:PassedToService = ecs.amazonaws.com`). Depois disso, o `create-service` funcionou.

### Linha do tempo (UTC)
| Hora | Evento |
|---|---|
| ~18:02 | `create-service`: o 1º deployment registrou as tasks em **`tg-bia-b`** e moveu a produção para ele |
| 18:06 | deployment inicial concluído (steady state) |
| 18:30 | `force-new-deployment`: novas tasks registradas em **`tg-bia-a`** (green) |
| 18:34 | BAKE_TIME com produção e teste em `tg-bia-a=100` |
| 18:35 | CLEAN_UP: tasks antigas paradas, targets de `tg-bia-b` em draining |
| 18:35:52 | deployment concluído, SUCCESSFUL |

Durante a janela observada (18:34 a 18:35), produção e teste responderam 200 o tempo todo.

### Aprendizado: os TGs revezam
No ECS nativo, o "blue" não fica preso a um TG. Já no **primeiro** deployment (criação do serviço), o ECS usou o TG alternativo (`tg-bia-b`) e trocou a produção para ele. No deploy seguinte, voltou para `tg-bia-a`. Fora de um deploy, as duas regras apontam para o mesmo TG; durante o deploy, a regra de teste (`formacao-test`) aponta para o green antes da troca.

Estado final: produção em `tg-bia-a`, com `task-def-bia-alb-bg:1`.

### Pendências
- IaC (Terraform) do cenário depois de aprovado na prática.
- Atualizar o README do lab de 20/12, cujos IDs de listener e de regra mudaram.
- Ao fim do lab: ASG `--max-size 0` (ou desired 0 no serviço) para não pagar EC2.
- `task-def-bia-alb-bg` tem `DB_PWD` em texto puro, herdado da :26. A troca da senha do RDS continua pendente.
