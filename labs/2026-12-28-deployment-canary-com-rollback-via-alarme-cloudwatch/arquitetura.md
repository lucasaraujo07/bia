# Desenho de Arquitetura — canary com rollback via alarme do CloudWatch

| Campo | Valor |
|---|---|
| Data | 2026-12-28 |
| Versão | v1 |
| Estado | Atual (comprovado por evidência N0) |

## Visão geral
O ALB divide o tráfego entre a versão atual e a nova e publica os erros 5XX da aplicação no CloudWatch. O alarme vigia essa métrica. Se ele dispara durante o deploy, o ECS devolve 100% do tráfego à versão anterior.

## Diagrama de topologia
```mermaid
flowchart LR
  user((Usuário e<br/>script de teste)) -->|"80 (redirect) / 443"| alb

  subgraph vpc["VPC vpc-07f729b1f94dcf36a · us-east-1a e us-east-1b"]
    alb["ALB bia-alb<br/>SG bia-alb"]
    blue["tg-bia-blue<br/>tipo ip"]
    green["tb-bia-green<br/>tipo ip"]
    subgraph ecs["cluster-bia-canary · Fargate"]
      svc["service-bia-alb-canary<br/>2 tasks, até 4 no deploy<br/>SG bia-fargate"]
    end
    rds[("RDS bia<br/>SG bia-db")]
  end

  metrica["CloudWatch<br/>HTTPCode_Target_5XX_Count"]
  alarme{{"Alarme bia-alb-canary-5xx<br/>mais de 5 por minuto"}}
  ecr[("ECR bia")]

  alb -->|"80% / 20% no canary"| blue & green
  blue & green -->|8080| svc
  svc -->|5432| rds
  ecr -.->|imagem| svc
  alb -.->|"erros 5XX da aplicação"| metrica
  metrica -.-> alarme
  alarme -.->|"ALARM: rollback"| svc
```

## Sequência do rollback
```mermaid
sequenceDiagram
  participant S as Script de teste
  participant ALB as bia-alb
  participant CW as Alarme bia-alb-canary-5xx
  participant ECS as service-bia-alb-canary
  ECS->>ECS: SCALE_UP: sobe a versão quebrada (health check passa)
  ECS->>ALB: 20% da produção na versão nova
  loop a cada acesso
    S->>ALB: GET /api/tarefas
    ALB-->>S: 200 na versão atual, 500 na nova
  end
  ALB->>CW: mais de 5 erros 5XX em 1 minuto
  CW->>ECS: estado ALARM (2 min 39 s a 3 min 42 s após o canary)
  ECS->>ALB: 100% na versão anterior (~15 s depois)
  ECS->>ECS: remove as tasks quebradas
  Note over ECS: ROLLBACK_SUCCESSFUL
```

## Quem detecta o quê
| Falha | Circuit breaker | Alarme |
|---|---|---|
| Task não sobe ou não passa no health check | Sim | Não |
| Task saudável, mas rota respondendo 500 | Não | **Sim**, se houver tráfego na rota |
| Alarme já disparado no início do deploy | Sim | Não: o deploy pode ficar sem essa proteção |

## Segurança
| Origem | Destino | Porta |
|---|---|---|
| Internet | `bia-alb` | 80, 443 |
| `bia-alb` | `bia-fargate` | 8080 |
| `bia-fargate` | `bia-db` | 5432 |

## Pontos de atenção
- O alarme cobre o ALB inteiro, inclusive a URL de teste e outros labs no `bia-alb`.
- O RDS é Single-AZ, `db.t3.micro` e compartilhado com a bia-dev: poucas conexões disponíveis.
- `DB_PWD` está em texto puro na task definition.
