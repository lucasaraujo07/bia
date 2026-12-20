# Desenho de Arquitetura — <nome do cenário>

| Campo | Valor |
|---|---|
| Data | AAAA-MM-DD |
| Versão | v1 |
| Estado | Atual (comprovado por evidência) / Proposto |
| Desafio da formação | ex.: Lab 3.0 — Desafio 01 |

## Visão geral
Duas ou três linhas sobre o objetivo da arquitetura.

## Diagrama de topologia
```mermaid
flowchart LR
  user((Lucas<br/>notebook)) -->|SSM Session Manager| ssm[AWS Systems Manager]

  subgraph conta[Conta AWS]
    subgraph regiao[Região]
      ecr[(Amazon ECR<br/>repo bia)]
      s3[(S3<br/>front estático)]
      subgraph vpc[VPC]
        subgraph pub[Sub-rede pública]
          ec2[EC2 bia-dev<br/>Docker + porteiro]
        end
        subgraph priv[Sub-rede privada]
          ecs[ECS cluster-bia<br/>service-bia]
          rds[(RDS PostgreSQL)]
        end
      end
    end
  end

  ssm --> ec2
  ec2 -->|5432 via túnel| rds
  ecs --> rds
  ecr --> ecs
```
> Ajustar ao estado real comprovado. Recursos propostos devem ter `(proposto)` no rótulo.

## Fluxo principal
```mermaid
sequenceDiagram
  participant Dev as Lucas
  participant EC2 as bia-dev
  participant ECR
  participant ECS as service-bia
  Dev->>EC2: ./deploy.sh (commit hash)
  EC2->>ECR: docker push bia:<hash>
  EC2->>ECS: nova task definition + update-service
  ECS-->>Dev: deployment COMPLETED
```

## Componentes
| Componente | Serviço | Função | HA | Custo aprox. |
|---|---|---|---|---|

## Segurança
- Acesso administrativo:
- Segredos:
- Security Groups (origem → destino : porta):

## Pontos de atenção (SPOF, custo, limites)
