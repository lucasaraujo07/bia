# Desenho de Arquitetura — bia-alb com deployment canary

| Campo | Valor |
|---|---|
| Data | 2026-12-27 |
| Versão | v1 |
| Estado | Atual (comprovado por evidência N0) |

## Visão geral
O `bia-alb` recebe as duas URLs e distribui para dois target groups. A cada deploy, o ECS sobe a versão nova no target group livre e troca os pesos das regras do listener.

## Diagrama de topologia
```mermaid
flowchart LR
  user((Usuário)) -->|"80 (redirect) / 443"| alb

  subgraph vpc["VPC vpc-07f729b1f94dcf36a · us-east-1a e us-east-1b"]
    alb["ALB bia-alb<br/>SG bia-alb"]
    prod{{"Regra default<br/>formacao"}}
    test{{"Regra prioridade 1<br/>formacao-test"}}
    blue["tg-bia-blue<br/>tipo ip"]
    green["tb-bia-green<br/>tipo ip"]
    subgraph ecs["cluster-bia-canary · Fargate"]
      svc["service-bia-alb-canary<br/>2 tasks · container Main<br/>SG bia-fargate"]
    end
    rds[("RDS bia<br/>SG bia-db")]
  end

  ecr[("ECR bia")]
  cw["CloudWatch Logs<br/>/ecs/task-def-bia-canary"]

  alb --> prod & test
  prod -->|"pesos trocados pelo ECS"| blue & green
  test -->|"100% na versão do deploy"| blue & green
  blue & green -->|8080| svc
  svc -->|5432| rds
  ecr -.->|"imagem via IP público"| svc
  svc -.-> cw
```

## Fluxo do canary
```mermaid
sequenceDiagram
  participant L as Lucas
  participant ECS as service-bia-alb-canary
  participant ALB as bia-alb
  L->>ECS: update-service (nova revisão)
  ECS->>ECS: SCALE_UP: tasks novas no target group livre
  ECS->>ALB: TEST_TRAFFIC_SHIFT: formacao-test vai para a versão nova
  ECS->>ALB: PRODUCTION_TRAFFIC_SHIFT: 20% por 5 min
  Note over ALB: 80% versão atual / 20% versão nova
  ECS->>ALB: 100% na versão nova
  ECS->>ECS: BAKE_TIME: 3 min com a versão antiga ainda no ar
  ECS-->>L: SUCCESSFUL (~11 min)
```

## Componentes
| Componente | Função | HA | Custo aprox. |
|---|---|---|---|
| `bia-alb` | Entrada HTTPS e divisão do tráfego | 2 AZs | US$ 0,0225/h + LCU |
| 2 tasks Fargate | Aplicação | 1a e 1b | US$ 0,025/h |
| 4 IPv4 públicos | 2 do ALB e 2 das tasks | — | US$ 0,02/h |
| RDS `bia` (db.t3.micro, 20 GB) | PostgreSQL | Single-AZ | US$ 0,018/h + disco |

## Segurança
| Origem | Destino | Porta |
|---|---|---|
| Internet | `bia-alb` | 80, 443 |
| `bia-alb` | `bia-fargate` | 8080 (entrada **e** saída liberadas) |
| `bia-fargate` | `bia-db` | 5432 |

- As tasks têm IP público, mas o SG só aceita a 8080 vinda do ALB.
- `DB_PWD` está em texto puro na task definition.

## Pontos de atenção
- Durante o deploy o serviço chega a 4 tasks.
- O RDS é Single-AZ e compartilhado com a bia-dev.
- No primeiro deploy não há versão anterior: a parte do tráfego fora do canary responde 503.
