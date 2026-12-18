# Arquitetura Atual — Projeto BIA na AWS

> Diagrama gerado em: 18/12/2026  
> Região: `us-east-1`  
> Estado: pós-resolução do RCA-BIA-2026-12-18

---

## Diagrama da Stack

```mermaid
graph TB
    subgraph Internet
        USER(["👤 Usuário"])
    end

    subgraph AWS["☁️ AWS — us-east-1"]

        subgraph VPC["🔲 VPC vpc-07f729b1f94dcf36a"]

            subgraph SG_ALB["🛡️ SG: bia-alb\n80/443 ← 0.0.0.0/0"]
                ALB["⚖️ Application Load Balancer\nbia-alb\nbia-alb-2045408609.us-east-1.elb.amazonaws.com"]
            end

            ALB -->|"HTTP :80\nListener → tg-bia-b"| TGB
            ALB -->|"HTTPS :443\nListener → tg-bia-b (100%)\ntg-bia-a (0%)"| TGB

            subgraph TG["🎯 Target Groups"]
                TGB["tg-bia-b\ntype: instance\nport 80\nHealthCheck: /api/versao\n✅ 2 targets healthy"]
                TGA["tg-bia-a\ntype: instance\nport 80\n⚪ 0 targets"]
            end

            subgraph AZ_A["📍 us-east-1a — subnet-01b63f396f937e05b"]
                subgraph SG_EC2_A["🛡️ SG: bia-ec2\nAll TCP ← bia-alb"]
                    EC2A["🖥️ EC2 i-077662c583da4f81f\nt3.micro\n172.31.81.186\nECS Agent ✅"]
                end
                subgraph TASK_A["📦 ECS Task\ntask-def-bia-alb:25"]
                    CONT_A["🐳 Container: bia\nimage: bia:7abb854\nport: 8080 → host:32773\nDB_HOST ✅\nDB_PORT ✅\nDB_USER ✅\nDB_PWD ✅\nDB_NAME ✅"]
                end
            end

            subgraph AZ_B["📍 us-east-1b — subnet-0c947c10bc1107c3b"]
                subgraph SG_EC2_B["🛡️ SG: bia-ec2\nAll TCP ← bia-alb"]
                    EC2B["🖥️ EC2 i-03b5eb7de8b22d98e\nt3.micro\n172.31.0.75\nECS Agent ✅"]
                end
                subgraph TASK_B["📦 ECS Task\ntask-def-bia-alb:25"]
                    CONT_B["🐳 Container: bia\nimage: bia:7abb854\nport: 8080 → host:32771\nDB_HOST ✅\nDB_PORT ✅\nDB_USER ✅\nDB_PWD ✅\nDB_NAME ✅"]
                end
            end

            subgraph SG_DB["🛡️ SG: bia-db\n5432 ← bia-ec2\n5432 ← bia-dev"]
                RDS["🗄️ RDS PostgreSQL 18.3\nIdentifier: bia\nbia.c0l2040i6ae2.us-east-1.rds.amazonaws.com\nt3.micro · Single-AZ\nDB: bia ✅"]
            end

            subgraph DEV["🖥️ EC2 bia-dev\nt3.micro · 172.31.0.28\nSG: bia-dev"]
                DEVBOX["Amazon Linux 2023\nDocker · AWS CLI\nNode.js 24 · Git"]
            end

        end

        subgraph ECR["📦 Amazon ECR"]
            REPO["Repository: bia\nImage atual: bia:7abb854"]
        end

        subgraph CW["📊 CloudWatch Logs"]
            LG1["/ecs/task-def-bia-alb ✅"]
            LG2["/ecs/task-def-bia"]
        end

        subgraph CB["🔧 CI/CD"]
            PIPE["CodePipeline\nbia-imersao-build-prod"]
            CBuild["CodeBuild\nBuild → Push ECR → Deploy ECS"]
        end

        subgraph CLUSTER["🏗️ ECS Cluster: cluster-bia-alb"]
            SVC["Service: service-bia-alb-bg\nRolling Update · desired: 2\nMin: 50% · Max: 100%"]
        end

    end

    USER -->|"HTTP/HTTPS"| ALB
    TGB --> EC2A
    TGB --> EC2B
    EC2A --- TASK_A
    EC2B --- TASK_B
    CONT_A -->|"TCP 5432"| RDS
    CONT_B -->|"TCP 5432"| RDS
    DEVBOX -->|"TCP 5432"| RDS
    CONT_A -.->|"logs"| LG1
    CONT_B -.->|"logs"| LG1
    REPO -.->|"pull image"| CONT_A
    REPO -.->|"pull image"| CONT_B
    PIPE --> CBuild
    CBuild -->|"push"| REPO
    CBuild -->|"deploy"| SVC
    SVC --- EC2A
    SVC --- EC2B
```

---

## Inventário de Recursos

| Recurso | Nome / ID | Tipo | Status |
|---------|-----------|------|--------|
| VPC | vpc-07f729b1f94dcf36a | VPC | ✅ |
| ALB | bia-alb | Application Load Balancer | ✅ active |
| Listener 1 | HTTP:80 → tg-bia-b | ALB Listener | ✅ |
| Listener 2 | HTTPS:443 → tg-bia-b (100%) / tg-bia-a (0%) | ALB Listener | ✅ |
| Target Group A | tg-bia-a | instance / port 80 | ⚪ sem targets |
| Target Group B | tg-bia-b | instance / port 80 | ✅ 2 healthy |
| ECS Cluster | cluster-bia-alb | EC2 launch type | ✅ ACTIVE |
| ECS Service | service-bia-alb-bg | Rolling Update | ✅ steady state |
| Task Definition | task-def-bia-alb:25 | bridge network | ✅ |
| EC2 (AZ-A) | i-077662c583da4f81f | t3.micro | ✅ running |
| EC2 (AZ-B) | i-03b5eb7de8b22d98e | t3.micro | ✅ running |
| RDS | bia | PostgreSQL 18.3 / t3.micro | ✅ available |
| EC2 Dev | bia-dev | t3.micro / AL2023 | ✅ running |
| ECR | bia | Repository | ✅ |
| Log Group | /ecs/task-def-bia-alb | CloudWatch Logs | ✅ |
| SG ALB | bia-alb (sg-0234c760a85142dd5) | Security Group | ✅ |
| SG EC2 | bia-ec2 (sg-06555757bc31fc926) | Security Group | ✅ |
| SG RDS | bia-db (sg-0e29e351da44dc6b3) | Security Group | ✅ |
| SG Dev | bia-dev (sg-017145f35438ef578) | Security Group | ✅ |

---

## Fluxo de Requisição

```
Usuário
  │
  ▼ HTTP:80 ou HTTPS:443
ALB bia-alb
  │
  ▼ forward → tg-bia-b
EC2 (AZ-A ou AZ-B) — porta dinâmica ECS
  │
  ▼ container bia:8080
Aplicação Node.js / Express
  │
  ▼ TCP:5432
RDS PostgreSQL — banco "bia"
```

## Fluxo de Deploy (CI/CD)

```
GitHub (push main)
  │
  ▼ webhook
CodePipeline
  │
  ▼
CodeBuild
  ├── docker build
  ├── docker push → ECR (bia:<commit-hash>)
  └── ecs update-service → cluster-bia-alb / service-bia-alb-bg
              │
              ▼ Rolling Update
        Nova Task Definition
        (task-def-bia-alb:N)
```
