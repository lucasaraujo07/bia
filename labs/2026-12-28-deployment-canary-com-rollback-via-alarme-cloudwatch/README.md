# Lab deployment-canary-com-rollback-via-alarme-cloudwatch

| Campo | Valor |
|---|---|
| Data | 2026-12-28 |
| Cenário das rules | Nenhum dos três: ALB + Fargate (`awsvpc`) com canary nativo do ECS. O mais próximo é o 3, sem cache |
| Estado | **Ativo**: ALB, RDS e 2 tasks Fargate ligados |
| Versão no ar (2026-12-28, 13:57) | `task-def-bia-canary:6`, imagem `bia:f1564c2-b0a6272` |
| Custo aproximado | US$ 0,09/h (≈ US$ 63/mês) + US$ 0,10/mês do alarme |
| Lab anterior | [bia-alb-com-deployment-canary](../2026-12-27-bia-alb-com-deployment-canary/README.md) (canary básico, mesmos recursos) |

> **Lembrete:** ao encerrar, zerar o serviço (`desired-count 0`, N2) e parar o RDS (N2). O ALB cobra mesmo sem tasks, e o RDS parado religa sozinho após 7 dias.

## Objetivo
Provar que o ECS desfaz sozinho um deploy com defeito, usando um alarme do CloudWatch e limitando o impacto a 20% do tráfego.

O health check usa `/api/versao`. Com `/api/tarefas` quebrada, as tasks continuam saudáveis e o circuit breaker não age: só o alarme enxerga o erro 500.

## Estratégia
| Etapa | Definição |
|---|---|
| 1. Alarme | `bia-alb-canary-5xx`: mais de 5 erros 5XX da aplicação em 1 minuto, medidos no ALB |
| 2. Vínculo | Alarme ligado ao serviço, com rollback ativado |
| 3. Canary | 20% por 5 min, depois 100% e mais 3 min de bake |
| 4. Falha intencional | Versão em que `/api/tarefas` sempre responde 500 |
| 5. Tráfego | Script acessa `/api/tarefas`, mede os erros e alimenta o alarme |
| 6. Validação | `ROLLBACK_SUCCESSFUL` e produção respondendo 200 |

Resultado: comprovado em dois testes ([resultados.md](resultados.md)).

## Recursos (fonte de verdade dos nomes, ver CLAUDE.md 2.4)
| Tipo | Nome real | ID / ARN (resumido) | Terraform |
|---|---|---|---|
| Alarme CloudWatch | `bia-alb-canary-5xx` | `alarm:bia-alb-canary-5xx` | import |
| Cluster ECS | `cluster-bia-canary` | `cluster/cluster-bia-canary` | data source |
| Serviço ECS | `service-bia-alb-canary` | `cluster-bia-canary/service-bia-alb-canary` | import |
| Task definition | `task-def-bia-canary` | container `Main`, porta 8080 | só referenciada |
| ALB | `bia-alb` | `app/bia-alb/0a9353d96dae0a3a` | import |
| Target group | `tg-bia-blue` (tipo ip) | `6836eb9a32c4d91d` | import |
| Target group | `tb-bia-green` (tipo ip) | `ea4388d494b6c419` | import |
| Listeners | HTTP:80 e HTTPS:443 | `…/5b82b0eaf54b20ed`, `…/543d02a6505b23d0` | import |
| Listener rule | teste, prioridade 1 | `…/5034e972a316d43c` | import |
| SG | `bia-alb` | `sg-0234c760a85142dd5` | import |
| SG | `bia-fargate` | `sg-0b1b594a5a0591d29` | import |
| SG | `bia-db` (compartilhado com a bia-dev) | `sg-0e29e351da44dc6b3` | import |
| ECR / RDS | `bia` / `bia` (db.t3.micro) | — | fora do escopo |

| URL | Uso |
|---|---|
| https://formacao.lucasaraujoesilva.com.br | Produção |
| https://formacao-test.lucasaraujoesilva.com.br | Teste do deploy |

### Revisões da task definition
| Revisão | Imagem | Uso |
|---|---|---|
| `:6` | `f1564c2-b0a6272` | **No ar.** Corrige as conexões do banco |
| `:1` e `:5` | `b0a6272` | Boa, mas com o defeito das conexões |
| `:2` | `7abb854` | Boa, mas com o defeito das conexões |
| `:3` e `:4` | `b0a51fc` | **Quebradas de propósito.** Só para testar rollback |

## Como repetir o teste
1. Confirmar que o alarme está em `OK` e que não há deploy em andamento. Se o deploy começar com o alarme em `ALARM`, ele pode ficar sem essa proteção.
   ```bash
   aws cloudwatch describe-alarms --alarm-names bia-alb-canary-5xx --query "MetricAlarms[].StateValue" --output text
   aws ecs list-service-deployments --cluster cluster-bia-canary --service service-bia-alb-canary --query "serviceDeployments[0].status" --output text
   ```
2. Iniciar **um** dos scripts. Sem tráfego em `/api/tarefas`, o alarme não tem o que medir.
   ```bash
   labs/2026-12-27-bia-alb-com-deployment-canary/scripts/medir-canary.sh   # fases, pesos, erros e alarme
   CLUSTER=cluster-bia-canary SERVICE=service-bia-alb-canary scripts/ecs/unix/check-canary.sh https://formacao.lucasaraujoesilva.com.br 30
   ```
3. Publicar a `task-def-bia-canary:3` (N2), mantendo o canary de 5 min.
4. Esperar o rollback e conferir se a produção voltou a responder 200.
5. Esperar o alarme voltar a `OK` antes do próximo deploy (hoje levou de 6 a 17 min).

Se o rollback automático falhar: `aws ecs stop-service-deployment --service-deployment-arn <arn> --stop-type ROLLBACK`.

## Como rodar o Terraform
```bash
cd labs/2026-12-28-deployment-canary-com-rollback-via-alarme-cloudwatch/terraform
terraform init
terraform fmt -check && terraform validate
terraform plan        # pronto = 24 to import, 0 to add, 0 to change, 0 to destroy
```
- **State:** local, em `terraform/terraform.tfstate` na bia-dev-claude. Não é versionado e só existirá após um `apply`.
- `apply`, mesmo só para efetivar imports, é **N2**; `destroy` é **N3**.
- **Dono dos recursos:** é este lab. Os labs de 20/12 e 27/12 descrevem parte dos mesmos recursos e **não devem ter `apply`**. Nenhum dos três teve até agora.

## Pendências
1. **Levar a correção das conexões para a `main`:** o commit `f1564c2` está só na branch local `claude/fix-conexoes-banco`. Uma imagem gerada a partir da `main` traz o defeito de volta.
2. Testar a versão corrigida com carga alta em produção; até aqui, só localmente.
3. Senha do banco em texto puro na task definition; a troca da senha do RDS segue pendente.
4. Incluir `VERSAO_API` nas revisões, para o `check-canary.sh` separar as versões.

## Documentos
- [arquitetura.md](arquitetura.md): topologia e sequência do rollback
- [decisoes.md](decisoes.md): D1 a D11
- [resultados.md](resultados.md): linha do tempo e provas
- [Registro da mudança](../../docs/mudancas/2026-12-28-rollback-automatico-canary.md)
