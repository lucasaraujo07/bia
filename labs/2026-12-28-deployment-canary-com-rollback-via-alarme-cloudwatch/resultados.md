# Resultados — 2026-12-28 (horário de Brasília)

**O ECS desfez sozinho os dois deploys da versão quebrada, sem a falha passar de 20% do tráfego.**

## Rollback pela versão quebrada
| Evento | 1º teste | 2º teste |
|---|---|---|
| Deploy da `:3` começa | 12:06:09 | 13:26:02 |
| 20% na versão quebrada | 12:08:23 | 13:28:26 |
| Alarme em `ALARM` | 12:12:05 | 13:31:05 |
| ECS inicia o rollback | 12:12:20 | 13:31:22 |
| `ROLLBACK_SUCCESSFUL` | 12:13:05 | 13:32:13 |
| Do canary ao alarme | 3 min 42 s | 2 min 39 s |
| Erros 5XX por minuto | 3, 10, 10, 8, 8 | 6, 15, 14 |
| Versão restaurada | `:2` | `:1` |

- **Motivo no ECS:** `Service deployment rolled back because of one or more active alarms.`
- **Circuit breaker no 1º teste:** 0 falhas. Só o alarme agiu.
- **No 2º teste**, todos os erros vieram do target group da versão quebrada.
- **Depois do rollback:** 40 de 40 acessos com 200 no 1º teste e 5 de 5 no 2º.

## Rollback falso (deploy da `:5`)
| Hora | Evento |
|---|---|
| 12:46:27 | Deploy de uma versão boa, com o `check-canary.sh` ainda sem pausa |
| 12:49:05 | Alarme dispara |
| 12:50:17 | `ROLLBACK_SUCCESSFUL` |

- Cerca de 1.250 acessos por minuto esgotaram as conexões do RDS: `remaining connection slots are reserved...`.
- A versão que já estava no ar teve 173 erros logo no minuto das 12:46, antes de a `:5` receber tráfego.
- **Causa:** `api/models/index.js` criava um `new Sequelize()` a cada requisição.

No deploy seguinte, da `:1` (13:05:48 a 13:22:36), a mesma carga derrubou três tasks na subida, durante as migrations. Ele terminou em `SUCCESSFUL` depois que o script parou. Como começou com o alarme em `ALARM`, o alarme não atuou.

## Correção
| Teste local: 577 acessos, 50 por vez, limite de 80 conexões | Antes | Depois |
|---|---|---|
| Respostas 200 | 80 | **577** |
| Erros 500 | 497 | **0** |
| Conexões no banco | esgotou as 80 | no máximo 5 |

Publicada pelo mesmo canary, como `task-def-bia-canary:6`:

| Hora | Evento |
|---|---|
| 13:46:14 | Deploy começa |
| 13:48:26 | 20% na versão corrigida |
| 13:54:01 | 100%, início do bake |
| 13:57:08 | `SUCCESSFUL`, sem nenhum 5XX e com o alarme em `OK` |

Conexões no RDS sob a carga do script: de 17 a 20 durante o canary e de 0 a 4 com 100% na versão nova. Falta testar com carga alta em produção.

## Lições
1. Health check e circuit breaker não substituem um alarme sobre as rotas de negócio.
2. O canary precisa durar mais que o tempo de reação do alarme.
3. O alarme só protege se houver tráfego na rota e se estiver em `OK` quando o deploy começa.
4. A carga de teste pode criar a própria falha: conferir de qual versão vêm os erros antes de culpar a nova.
