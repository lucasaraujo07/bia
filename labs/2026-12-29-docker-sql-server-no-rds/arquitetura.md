# Desenho de Arquitetura — SQL Server em Docker para o RDS

| Campo | Valor |
|---|---|
| Data | 2026-12-29 |
| Versão | v1 |
| Estado | Atual. Recursos comprovados por evidência; container, túnel e cópia para o S3 conforme relato do Lucas |
| Desafio da formação | Lab à parte: migração de SQL Server |

## Visão geral
Um SQL Server em container recebe o banco por restore. O backup vai para o S3, e o RDS o restaura com a opção `SQLSERVER_BACKUP_RESTORE`. A EC2 é o único caminho até o RDS.

## Diagrama de topologia
```mermaid
flowchart LR
  vm((VM local<br/>do Lucas))

  subgraph conta["Conta AWS / us-east-1"]
    subgraph vpc["VPC default vpc-07f729b1f94dcf36a"]
      subgraph aza["us-east-1a"]
        subgraph sgec2["SG docker-sqlserver"]
          ec2["EC2 sql-docker<br/>container SQL Server"]
        end
      end
      subgraph azb["us-east-1b"]
        subgraph sgrds["SG docker-sql-rds"]
          rds[("RDS sqlserver-docker<br/>SQL Server Express 2019<br/>banco AdventuredWorks")]
        end
      end
    end
    s3[("S3<br/>sqlserver-docker-backup")]
    og["Option group<br/>backuprestoresqlserver"]
    role["IAM role<br/>role-option-group-rds-backup-restore"]
  end

  vm -->|"SSH 22 + túnel, só IP /32"| ec2
  ec2 -->|"TCP 1433"| rds
  ec2 -->|"envia .bak"| s3
  s3 -->|"restore nativo"| rds
  og -.->|"associado"| rds
  role -.->|"IAM_ROLE_ARN"| og
```

## Fluxo principal
```mermaid
sequenceDiagram
  participant VM as VM local
  participant EC2 as sql-docker (container)
  participant S3 as sqlserver-docker-backup
  participant RDS as sqlserver-docker
  VM->>EC2: SSH com chave .pem e túnel
  VM->>EC2: restore do banco no container
  EC2->>S3: cópia do .bak
  VM->>RDS: pede o restore nativo (cliente e caminho não verificados)
  RDS->>S3: lê o .bak usando a role do option group
  RDS-->>RDS: Restore is complete (29/12, 15:06)
```

## Componentes
| Componente | Serviço | Função | HA | Custo aprox. |
|---|---|---|---|---|
| `sql-docker` | EC2 c7i-flex.large | SQL Server em container e ponto de acesso | Não | US$ 0,085/h |
| `sqlserver-docker` | RDS db.t3.micro | Banco de destino | Não (Single-AZ) | US$ 0,04/h |
| `sqlserver-docker-backup` | S3 | Passagem dos `.bak` | Gerenciado | Centavos/mês |
| `backuprestoresqlserver` | Option group | Habilita o restore nativo | — | Sem custo |

Custos são estimativas, sem consulta à tabela de preços.

## Segurança
- **Acesso administrativo:** SSH com chave, liberado para um único IP `/32`.
- **Segredos:** nenhuma senha no repositório.
- **Security Groups:**
  - IP do Lucas → `docker-sqlserver` : 22
  - `docker-sqlserver` → `docker-sql-rds` : 1433
- **RDS:** sem acesso público e com disco criptografado, mas em subnet pública da VPC default. Quem o protege é o SG.
- **EC2:** IMDSv2 obrigatório; disco **sem** criptografia.

## Pontos de atenção (SPOF, custo, limites)
- EC2 e RDS em uma única zona, e o RDS sem backup automático.
- SQL Server Express limita cada banco a 10 GB.
- O disco da EC2 tem 8 GB para sistema, imagem do SQL Server e arquivos `.bak`.
- O IP público da EC2 muda a cada parada, e o do Lucas pode mudar: nos dois casos o SSH deixa de funcionar até o ajuste.
