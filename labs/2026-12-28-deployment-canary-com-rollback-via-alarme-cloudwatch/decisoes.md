# Decisões — Lab deployment-canary-com-rollback-via-alarme-cloudwatch

Formato: contexto → decisão → alternativas → consequências.

D1 a D5 vêm do [lab de 27/12](../2026-12-27-bia-alb-com-deployment-canary/decisoes.md) e continuam valendo; os comentários do Terraform usam esses números.

| Nº | Decisão herdada |
|---|---|
| D1 | Provider AWS `~> 6.0`, necessário para o canary nativo |
| D2 | Cluster só referenciado |
| D3 | Task definition fora do import, porque contém a senha do banco |
| D4 | Role do ECS em variável e log group só documentado, por falta de leitura no IAM |
| D5 | `default_tags` desligado e `ignore_changes` no que o ECS altera a cada deploy |

## D6 — Métrica `HTTPCode_Target_5XX_Count`
- **Contexto:** o ALB também gera 5XX próprios, até 21 por hora mesmo quase sem tráfego.
- **Decisão:** contar só os 5XX devolvidos pela aplicação.
- **Alternativas:** `HTTPCode_ELB_5XX_Count`, com risco de alarme falso; métrica por target group, que exigiria dois alarmes, pois as cores se alternam.
- **Consequências:** cobre todos os 5XX, não só o 500, e soma as duas versões.

## D7 — Mais de 5 erros em 1 minuto, com 1 período
- **Contexto:** pedido do Lucas; o objetivo é reagir rápido.
- **Decisão:** `> 5`, período de 60 s, 1 de 1; ausência de dados conta como normal.
- **Alternativas:** percentual de erro ou 2 de 3 períodos, mais estáveis e mais lentos.
- **Consequências:** dispara no 6º erro. Uma rajada curta já basta, como mostrou o rollback falso.

## D8 — Canary de 5 minutos
- **Contexto:** o serviço estava com 3 min. Nos testes, o alarme levou de 2 min 39 s a 3 min 42 s para disparar.
- **Decisão:** 5 min de canary e 3 de bake.
- **Alternativas:** 3 min, com risco de a versão quebrada chegar a 100%.
- **Consequências:** o deploy completo leva cerca de 11 min.

## D9 — Carga do script limitada e só na produção
- **Contexto:** a versão antiga abria um pool de conexões por requisição e esgotava o `db.t3.micro`.
- **Decisão:** `medir-canary.sh` com 20 acessos por rodada, 2 por vez; `check-canary.sh` com pausa de 0,5 s (`PAUSA=`).
- **Alternativas:** sem limite, o que gerou o rollback falso de 12:50.
- **Consequências:** erros na URL de teste não antecipam o rollback, porque os scripts não chamam `/api/tarefas` nela.

## D10 — Imagens de teste sobre a versão no ar
- **Contexto:** pouco disco na bia-dev-claude e necessidade de isolar a mudança.
- **Decisão:** partir da imagem publicada e trocar só o arquivo alterado.
- **Alternativas:** build completo pelo `Dockerfile`.
- **Consequências:** a única diferença é a que está em teste. A versão definitiva deve sair do build normal, a partir da `main`.

## D11 — Este lab é o dono no Terraform
- **Contexto:** os labs de 20/12, 27/12 e 28/12 descrevem recursos em comum, e nenhum teve `apply`.
- **Decisão:** só este pode ter `apply`. O grace period ficou em 60 s, igual ao serviço.
- **Alternativas:** um Terraform só para o alarme, separado do serviço que o usa.
- **Consequências:** o código dos labs anteriores passa a ser histórico.

## Desvios das rules
- Fargate e CANARY 100/200; as rules pedem EC2 e rolling 50/100. É inerente ao objetivo.
- Task com 256 de CPU e 512 MB; as rules pedem 1024 e 400 MB no container.
- `deregistration_delay` de 300 s; as rules pedem 30 s.
