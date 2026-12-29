# Plano de Mudança — Rollback automático do canary por alarme de 5XX

| Campo | Valor |
|---|---|
| Data | 2026-12-28 |
| Nível | N2 |
| Solicitante | Lucas |
| Executor | Claude Code (após APROVADO) |
| Status | Executado; deploy de teste revertido pelo ECS, como esperado |

## Contexto
Provar que o ECS desfaz um canary quando a aplicação sobe saudável, mas responde 500. O health check usa `/api/versao`, então o circuit breaker não vê essa falha.

## O que mudou
| Item | Antes | Depois |
|---|---|---|
| Alarme `bia-alb-canary-5xx` | não existia | `HTTPCode_Target_5XX_Count` no `bia-alb`, soma > 5 em 60 s, 1 de 1 |
| Alarme no `service-bia-alb-canary` | desligado | ligado, com rollback |
| Canary / bake | 3 min / 2 min | 5 min / 3 min |
| `medir-canary.sh` | só a página inicial | também 20 acessos por rodada em `/api/tarefas` (produção) |

- Versão quebrada: commit `b0a51fc`, branch local `claude/test-quebra-tarefas` (**nunca integrar em `main`**), imagem `bia:b0a51fc`, `task-def-bia-canary:3`.
- A imagem é a `bia:7abb854` com apenas `api/controllers/tarefas.js` trocado.

## Linha do tempo (Brasília)
| Hora | Evento |
|---|---|
| 12:06:09 | Deploy de `task-def-bia-canary:3` começa |
| ~12:08:23 | 20% da produção na versão quebrada |
| 12:12:05 | Alarme passa de `OK` para `ALARM` |
| 12:12:20 | ECS inicia o rollback |
| 12:13:05 | `ROLLBACK_SUCCESSFUL` |

5XX por minuto no ALB: 3 (12:08), 10 (12:09), 10 (12:10), 8 (12:11).

## Validação
- Motivo no ECS: `Service deployment rolled back because of one or more active alarms.`
- Circuit breaker: 0 falhas. Só o alarme agiu.
- Commit em produção antes e depois: `7abb854` (`task-def-bia-canary:2`), 2 de 2 tasks, peso 100%.
- `/api/tarefas` após o rollback: 40 de 40 com 200.

## Mudanças seguintes no mesmo dia
| Hora | Deploy | Quem | Resultado |
|---|---|---|---|
| 12:46 | `:5` | Lucas | rollback falso: carga do script esgotou as conexões do RDS |
| 13:05 | `:1` | Lucas | `SUCCESSFUL` |
| 13:26 | `:3` | Lucas | rollback pelo alarme, como esperado |
| 13:46 | `:6`, correção das conexões | Claude, após aprovação | `SUCCESSFUL`, sem 5XX |

- **Em produção no fim do dia:** `task-def-bia-canary:6`, imagem `f1564c2-b0a6272`. Para voltar: `task-def-bia-canary:1` (`b0a6272`).
- `check-canary.sh` ganhou uma pausa de 0,5 s entre os acessos.
- Detalhes e provas: [resultados do lab](../../labs/2026-12-28-deployment-canary-com-rollback-via-alarme-cloudwatch/resultados.md).

## Lições
- O alarme levou ~3 min 40 s após o início do canary, embora o limite já tivesse sido passado no minuto das 12:09. **Com o canary antigo de 3 min, a versão quebrada já teria recebido 100% da produção.**
- Sem tráfego em `/api/tarefas`, o alarme não teria o que medir: o rollback depende de tráfego real ou do script.
- O alarme cobre o ALB inteiro, inclusive o lab blue/green e a URL de teste.

## Rollback da mudança
1. `update-service` com `alarms.enable=false` (N2).
2. `aws cloudwatch delete-alarms --alarm-names bia-alb-canary-5xx` (N3).
