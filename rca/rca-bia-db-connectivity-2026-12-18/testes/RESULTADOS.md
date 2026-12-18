# Resultados dos Testes — Pós-Resolução

> Data: 18/12/2026  
> Executor: Lucas Araujo e Silva · Kiro (IA)  
> Ambiente: Produção — `us-east-1`

---

## 1. Health Check da Aplicação

### Via HTTPS (ALB)
```
$ curl -sk https://bia-alb-2045408609.us-east-1.elb.amazonaws.com/api/versao

Bia 4.3.0
```
**Status:** ✅ HTTP 200

---

### Via HTTP (ALB — listener recém-criado)
```
$ curl -sv http://bia-alb-2045408609.us-east-1.elb.amazonaws.com/api/versao

*   Trying 13.218.29.159:80...
* Connected to bia-alb-2045408609.us-east-1.elb.amazonaws.com (13.218.29.159) port 80
< HTTP/1.1 200 OK
< Content-Type: text/html; charset=utf-8
< X-Powered-By: Express
< Access-Control-Allow-Origin: *
<
Bia 4.3.0
```
**Status:** ✅ HTTP 200

---

## 2. Leitura de Tarefas (GET /api/tarefas)

```
$ curl -sk https://bia-alb-2045408609.us-east-1.elb.amazonaws.com/api/tarefas

{"dbTime":34,"data":[]}
```
**Status:** ✅ Conexão com banco estabelecida — retorno vazio esperado (banco limpo)

---

## 3. Inserção de Tarefa via HTTPS (POST /api/tarefas)

```
$ curl -sk -X POST https://bia-alb-2045408609.us-east-1.elb.amazonaws.com/api/tarefas \
  -H "Content-Type: application/json" \
  -d '{"titulo":"Tarefa de teste diagnóstico","dia_atividade":"2026-09-19","importante":true}'

{
  "uuid": "88b8cd10-fb1a-11f1-ba27-ef2f78e158d2",
  "titulo": "Tarefa de teste diagnóstico",
  "dia_atividade": "2026-09-19",
  "importante": true,
  "updatedAt": "2026-12-18T19:38:00.674Z",
  "createdAt": "2026-12-18T19:38:00.674Z"
}
```
**Status:** ✅ Inserção realizada com sucesso — UUID gerado

---

## 4. Inserção de Tarefa via HTTP (POST /api/tarefas)

```
$ curl -s -X POST http://bia-alb-2045408609.us-east-1.elb.amazonaws.com/api/tarefas \
  -H "Content-Type: application/json" \
  -d '{"titulo":"Teste INSERT via HTTP","dia_atividade":"2026-09-20","importante":false}'

{
  "uuid": "a76658e0-fb1a-11f1-ba27-ef2f78e158d2",
  "titulo": "Teste INSERT via HTTP",
  "dia_atividade": "2026-09-20",
  "importante": false,
  "updatedAt": "2026-12-18T19:38:52.142Z",
  "createdAt": "2026-12-18T19:38:52.142Z"
}
```
**Status:** ✅ Inserção via HTTP (porta 80) realizada com sucesso

---

## 5. Verificação de Persistência (GET após POST)

```
$ curl -s http://bia-alb-2045408609.us-east-1.elb.amazonaws.com/api/tarefas

{
  "dbTime": 49,
  "data": [
    {
      "uuid": "88b8cd10-fb1a-11f1-ba27-ef2f78e158d2",
      "titulo": "Tarefa de teste diagnóstico",
      "dia_atividade": "2026-09-19",
      "importante": true,
      "createdAt": "2026-12-18T19:38:00.674Z",
      "updatedAt": "2026-12-18T19:38:00.674Z"
    },
    {
      "uuid": "a76658e0-fb1a-11f1-ba27-ef2f78e158d2",
      "titulo": "Teste INSERT via HTTP",
      "dia_atividade": "2026-09-20",
      "importante": false,
      "createdAt": "2026-12-18T19:38:52.142Z",
      "updatedAt": "2026-12-18T19:38:52.142Z"
    }
  ]
}
```
**Status:** ✅ 2 registros persistidos e retornados corretamente

---

## 6. Status do ECS Service

```
Service:          service-bia-alb-bg
Task Definition:  task-def-bia-alb:25
Desired Count:    2
Running Count:    2
Pending Count:    0
Rollout State:    COMPLETED
Event:            (service service-bia-alb-bg) has reached a steady state.
```
**Status:** ✅ Steady state — 2 tasks rodando com revisão :25

---

## 7. Health dos Targets no ALB

```
Target Group: tg-bia-b
  ├── i-077662c583da4f81f : 32773  →  healthy ✅
  └── i-03b5eb7de8b22d98e : 32771  →  healthy ✅

Target Group: tg-bia-a
  └── (sem targets registrados)
```
**Status:** ✅ Todos os targets saudáveis

---

## 8. CloudWatch Logs

```
Log Group:   /ecs/task-def-bia-alb  ✅ (criado em 18/12/2026)
Log Stream:  ecs/bia/0febd96a324147c684706161e7020332

Últimos eventos:
  > bia@4.3.0 start
  > node start.js
  Servidor rodando na porta 8080
  Executing (default): SELECT "uuid", "titulo", ... FROM "Tarefas" AS "Tarefas";
  [DB] tarefas - 73ms
  Executing (default): SELECT "uuid", "titulo", ... FROM "Tarefas" AS "Tarefas";
  [DB] tarefas - 41ms
```
**Status:** ✅ Logs fluindo — sem erros de conexão com banco

---

## Resumo dos Testes

| Teste | Método | Protocolo | Resultado |
|-------|--------|-----------|-----------|
| Health check | GET /api/versao | HTTPS | ✅ 200 OK |
| Health check | GET /api/versao | HTTP | ✅ 200 OK |
| Leitura banco | GET /api/tarefas | HTTPS | ✅ 200 OK |
| Inserção | POST /api/tarefas | HTTPS | ✅ 201 Created |
| Inserção | POST /api/tarefas | HTTP | ✅ 201 Created |
| Persistência | GET /api/tarefas | HTTP | ✅ 2 registros retornados |
| ECS Service | — | — | ✅ Steady state |
| ALB Targets | — | — | ✅ 2/2 healthy |
| CloudWatch | — | — | ✅ Logs ativos |
