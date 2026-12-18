# RCA — Falha na Inserção de Dados no Banco de Dados BIA

| Campo               | Valor                                              |
|---------------------|----------------------------------------------------|
| **ID**              | RCA-BIA-2026-12-18                                 |
| **Data do incidente**| 18/12/2026                                        |
| **Data da resolução**| 18/12/2026                                        |
| **Severidade**      | Alta — funcionalidade principal da aplicação afetada |
| **Serviço afetado** | Aplicação BIA — `POST /api/tarefas`                |
| **Ambiente**        | Produção — `cluster-bia-alb` / `us-east-1`        |
| **Responsável**     | Lucas Araujo e Silva                               |
| **Aplicadores**     | Lucas Araujo e Silva · Kiro (IA — AWS DevOps Engineer) |

---

## 1. Resumo

A aplicação BIA, rodando em containers ECS no cluster `cluster-bia-alb`, não conseguia inserir dados no banco de dados PostgreSQL hospedado no RDS. Requisições `POST /api/tarefas` não persistiam dados. Adicionalmente, o ALB não respondia em HTTP (porta 80) e as tasks ECS não geravam logs no CloudWatch, impossibilitando o diagnóstico pela rota convencional.

---

## 2. Timeline

| Horário (UTC)  | Evento |
|----------------|--------|
| ~19:00         | Problema reportado: app não insere dados no banco |
| 19:05          | Início do diagnóstico — coleta de estado do cluster, RDS e Security Groups |
| 19:10          | Identificado `DB_NAME` ausente na task definition `:22` |
| 19:12          | Identificada regra de SG invertida em `bia-ec2` |
| 19:15          | Criada nova revisão `task-def-bia-alb:25` com `DB_NAME=bia` |
| 19:17          | Service `service-bia-alb-bg` atualizado para revisão `:25` |
| 19:18          | Regra invertida TCP 5432 ← `bia-db` removida de `bia-ec2` |
| 19:20          | Rolling update concluído — 2 tasks `:25` em RUNNING/healthy |
| 19:22          | Descoberto que ALB não tinha listener HTTP:80 |
| 19:23          | Descoberto que log group `/ecs/task-def-bia-alb` não existia |
| 19:35          | Listener HTTP:80 criado no ALB apontando para `tg-bia-b` |
| 19:37          | Log group `/ecs/task-def-bia-alb` criado manualmente |
| 19:38          | Testes de INSERT e GET confirmados com sucesso via HTTP e HTTPS |
| 19:40          | Logs das tasks fluindo normalmente para CloudWatch |

---

## 3. Causa Raiz

Foram identificados **5 problemas independentes**, todos contribuindo para a falha total ou para dificultar o diagnóstico.

### Problema 1 — `DB_NAME` ausente na Task Definition (causa raiz principal)

A task definition `task-def-bia-alb:22` definia apenas `DB_HOST`, `DB_PORT`, `DB_USER` e `DB_PWD`. A variável `DB_NAME` não estava presente.

O código em `config/database.js` tem o banco hardcoded como `"bia"`, então a conexão com o banco correto funcionava — mas a ausência da variável indica que a task definition foi criada/atualizada manualmente sem seguir o template completo, e qualquer futura versão do código que leia `process.env.DB_NAME` quebraria silenciosamente.

### Problema 2 — Task Definition desatualizada no Service

O service `service-bia-alb-bg` estava rodando a revisão `:22` e nunca havia sido atualizado para uma revisão com `DB_NAME`. Combinado com o problema 1, isso significava que todas as tasks em execução estavam sem a variável.

### Problema 3 — Regra de Security Group invertida em `bia-ec2`

O security group `bia-ec2` possuía uma inbound rule `TCP 5432 ← sg bia-db`. Essa regra permite que o RDS acesse a EC2 na porta 5432, o que não faz sentido operacional e indica que a regra foi criada na direção errada durante a configuração inicial. A regra correta (`bia-db` aceitar conexões de `bia-ec2`) já existia no lugar correto.

### Problema 4 — ALB sem listener HTTP:80

O ALB `bia-alb` foi provisionado apenas com listener HTTPS:443. Não havia listener HTTP:80, fazendo com que todo acesso via HTTP resultasse em `Connection refused`. O security group `bia-alb` tinha a porta 80 liberada, mas o listener nunca foi criado.

### Problema 5 — Log group do CloudWatch inexistente

A task definition configurava `awslogs-create-group: true` para o log group `/ecs/task-def-bia-alb`, mas a `ecsTaskExecutionRole` não possui a permissão `logs:CreateLogGroup`. Por isso o grupo nunca foi criado e nenhum log das tasks era visível, tornando o diagnóstico cego.

---

## 4. Before / After

### 4.1 Task Definition

| Campo              | Antes (`:22`)                          | Depois (`:25`)                             |
|--------------------|----------------------------------------|--------------------------------------------|
| Revisão            | `task-def-bia-alb:22`                  | `task-def-bia-alb:25`                      |
| `DB_HOST`          | ✅ Presente                             | ✅ Presente                                 |
| `DB_PORT`          | ✅ Presente                             | ✅ Presente                                 |
| `DB_USER`          | ✅ Presente                             | ✅ Presente                                 |
| `DB_PWD`           | ✅ Presente                             | ✅ Presente                                 |
| `DB_NAME`          | ❌ Ausente                              | ✅ Presente (`bia`)                         |

### 4.2 ECS Service

| Campo              | Antes                                  | Depois                                     |
|--------------------|----------------------------------------|--------------------------------------------|
| Task Definition    | `task-def-bia-alb:22`                  | `task-def-bia-alb:25`                      |
| Running Tasks      | 2 (sem `DB_NAME`)                      | 2 (com `DB_NAME`)                          |
| Rollout State      | COMPLETED (revisão desatualizada)      | COMPLETED (revisão correta)                |

### 4.3 Security Group `bia-ec2`

| Campo              | Antes                                              | Depois                                     |
|--------------------|----------------------------------------------------|--------------------------------------------|
| Inbound Rule 1     | All TCP ← `bia-alb` ✅                              | All TCP ← `bia-alb` ✅                      |
| Inbound Rule 2     | TCP 5432 ← `bia-db` ❌ (invertida)                  | — (removida)                               |

### 4.4 ALB Listeners

| Campo              | Antes                                  | Depois                                     |
|--------------------|----------------------------------------|--------------------------------------------|
| HTTPS:443          | ✅ Presente → `tg-bia-b` (peso 100)     | ✅ Presente (inalterado)                    |
| HTTP:80            | ❌ Ausente                              | ✅ Criado → `tg-bia-b`                      |

### 4.5 CloudWatch Logs

| Campo              | Antes                                  | Depois                                     |
|--------------------|----------------------------------------|--------------------------------------------|
| Log group          | ❌ `/ecs/task-def-bia-alb` não existia  | ✅ Criado                                   |
| Streams das tasks  | ❌ Sem streams                          | ✅ Streams criadas e recebendo logs         |

---

## 5. Impacto

- **Funcional:** `POST /api/tarefas` não persistia dados (falha silenciosa ou erro de conexão dependendo da versão do código).
- **Observabilidade:** Ausência total de logs das tasks ECS impossibilitava diagnóstico via CloudWatch.
- **Acesso:** Usuários acessando via HTTP (porta 80) recebiam `Connection refused`.

---

## 6. Ações Corretivas Realizadas

| # | Ação | Status |
|---|------|--------|
| 1 | Criada revisão `task-def-bia-alb:25` com `DB_NAME=bia` | ✅ Concluído |
| 2 | Service `service-bia-alb-bg` atualizado para `:25` com `forceNewDeployment` | ✅ Concluído |
| 3 | Regra invertida TCP 5432 ← `bia-db` removida de `bia-ec2` | ✅ Concluído |
| 4 | Listener HTTP:80 criado no ALB `bia-alb` → `tg-bia-b` | ✅ Concluído |
| 5 | Log group `/ecs/task-def-bia-alb` criado no CloudWatch | ✅ Concluído |

---

## 7. Ações Preventivas Recomendadas

| # | Ação | Prioridade | Responsável |
|---|------|------------|-------------|
| 1 | Adicionar permissão `logs:CreateLogGroup` na `ecsTaskExecutionRole` via console IAM | Alta | Lucas Araujo e Silva |
| 2 | Incluir `DB_NAME` no template de task definition usado pelo pipeline (buildspec.yml / parâmetros do CodeBuild) | Alta | Lucas Araujo e Silva |
| 3 | Criar checklist de validação pós-deploy: versão da task def, variáveis de ambiente, health dos targets | Média | Time BIA |
| 4 | Adicionar health check ativo na task definition (endpoint `/api/versao`) para detectar falhas mais rápido | Média | Time BIA |
| 5 | Documentar no README quais variáveis de ambiente são obrigatórias para a aplicação funcionar | Baixa | Time BIA |

---

## 8. Lições Aprendidas

1. **Variáveis de ambiente críticas devem ser validadas no pipeline**, não descobertas em produção. Um step de `env-check` no buildspec evitaria este incidente.
2. **Logs são o primeiro recurso de diagnóstico** — a ausência do log group atrasou significativamente a análise. A permissão `logs:CreateLogGroup` deve ser padrão na execution role.
3. **Security Groups devem ser revisados na criação**, não apenas na falha. Uma regra invertida é difícil de detectar sem inspeção ativa.
4. **ALB listeners devem ser criados e validados junto com o ALB**, não assumidos como configurados.
