# Desenho de Arquitetura — Lab blue-green-deployment

| Campo | Valor |
|---|---|
| Data | 2026-12-20 |
| Versão | v1 |
| Estado | Atual (comprovado por evidência N0 em 2026-12-20) |
| Cenário das rules | 2 (com ALB) + blue/green nativo do ECS |

## Visão geral
O ECS faz o deploy blue/green nativo (`strategy: BLUE_GREEN`) num cluster EC2 atrás de um ALB. Cada deploy sobe a nova revisão no target group ocioso, valida pela regra de teste e, depois do bake time (3 min), troca a regra de produção do listener HTTPS para o novo target group.

## Diagrama de topologia
```mermaid
flowchart LR
  user((Usuário)) -->|HTTP 80| http
  user -->|HTTPS 443| https

  subgraph vpc[VPC vpc-07f729b1f94dcf36a — us-east-1a / us-east-1b]
    subgraph albsg[SG bia-alb]
      alb[ALB bia-alb<br/>internet-facing]
      http[Listener HTTP:80<br/>forward fixo]
      https[Listener HTTPS:443<br/>regra prod = default<br/>regra teste = prioridade 1]
    end
    tga[tg-bia-a<br/>instance · /api/versao<br/>prod 0%]
    tgb[tg-bia-b<br/>instance · /api/versao<br/>prod 100%]:::ativo
    subgraph ec2sg[SG bia-ec2]
      asg[ASG Infra-ECS-…-ECSAutoScalingGroup<br/>stack CloudFormation · 0/0/0]:::cfn
      svc[service-bia-alb-bg<br/>task-def-bia-alb:27 · bridge · desired 0]
    end
    subgraph dbsg[SG bia-db · compartilhado com bia-dev]
      rds[(RDS bia<br/>PostgreSQL · stopped)]
    end
  end
  ecr[(ECR bia<br/>bia:b0a6272)]

  http --> tgb
  https -->|prod 100%| tgb
  https -.->|teste / 0%| tga
  tga & tgb --> asg
  asg --- svc
  ecr --> svc
  svc -->|5432| rds

  classDef ativo fill:#ddf5dd,stroke:#2a8a2a
  classDef cfn fill:#eeeeee,stroke:#888,stroke-dasharray:4 3
```

Legenda: verde = target group de produção hoje. Tracejado = recurso da stack CloudFormation, que o Terraform só referencia.

## Fluxo principal (deploy blue/green)
```mermaid
sequenceDiagram
  participant P as Pipeline (CodeBuild)
  participant ECS as ECS service-bia-alb-bg
  participant ALB as Listener HTTPS:443
  participant G as TG ocioso (tg-bia-a)
  participant B as TG produção (tg-bia-b)
  P->>ECS: nova revisão task-def-bia-alb:N
  ECS->>G: registra tasks green
  ECS->>ALB: regra de teste → G
  Note over ECS,G: health check /api/versao
  ECS->>ALB: regra de produção → G (100%)
  Note over ECS: bake time 3 min
  ECS->>B: drena e para as tasks blue
```

## Componentes
| Componente | Nome real | Gerenciado por |
|---|---|---|
| Cluster ECS | `cluster-bia-alb` | CloudFormation (só referenciado) |
| ASG / capacity provider | `Infra-ECS-Cluster-cluster-bia-alb-ff935a86-*` | CloudFormation (só referenciado) |
| Serviço | `service-bia-alb-bg` | Terraform (import) |
| Task definition | `task-def-bia-alb` (rev. 27) | Pipeline (só referenciada, D3) |
| ALB | `bia-alb` | Terraform (import) |
| Target groups | `tg-bia-a`, `tg-bia-b` | Terraform (import) |
| Listeners | HTTP:80, HTTPS:443 + regra de teste | Terraform (import) |
| SGs | `bia-alb`, `bia-ec2`, `bia-db` | Terraform (import) |
| Role blue/green | `role-bia-blue-green-deployment` | Fora (lacuna de IAM read, D4) |

## Segurança
- `bia-alb`: entrada 80/443 de `0.0.0.0/0` e 443 de prefix list (CDN). Saída TCP para `bia-ec2` e 443.
- `bia-ec2`: entrada TCP 0–65535 só de `bia-alb` (portas dinâmicas do modo bridge).
- `bia-db`: entrada 5432 de `bia-dev`, `bia-ec2` e `bia-web`. RDS não é público.
- A task definition guarda `DB_PWD` em texto puro no `environment`. Isso foge às boas práticas, mas é aceito pela rule (Secrets Manager está fora do escopo da formação). Ver D3.

## Pontos de atenção (SPOF, custo, limites)
- **HTTP:80 fixo em `tg-bia-b`**: o ECS só troca as regras do listener HTTPS. Depois da próxima troca, o tráfego HTTP iria para o target group antigo, sem tasks. Ver D5.
- **Custo**: o ALB ativo custa cerca de US$ 0,0225/h, mais 2 IPv4 públicos a US$ 0,005/h cada. Dá uns US$ 0,03/h, perto de US$ 22/mês, mesmo com desired 0.
- **SPOF**: com o ASG e o serviço em 0, a aplicação está fora do ar por decisão do lab, não por falha.
