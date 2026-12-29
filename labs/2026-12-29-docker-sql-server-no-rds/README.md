# Lab docker-sql-server-no-rds

| Campo | Valor |
|---|---|
| Data | 2026-12-29 (montado entre a noite de 28/12 e a tarde de 29/12) |
| Cenário das rules | Nenhum dos três: não usa ECS nem ALB. Lab à parte, de migração de SQL Server |
| Estado | **Ativo**: EC2 `sql-docker` e RDS `sqlserver-docker` ligados (29/12, 15:42) |
| Custo aproximado | US$ 0,13/h com os dois ligados (estimativa, sem consulta à tabela de preços), mais discos e S3 |

> **Lembrete:** ao encerrar, parar a EC2 e o RDS (N2). Parados, os discos continuam cobrando, e o RDS religa sozinho após 7 dias.

## Objetivo
Levar um banco SQL Server de um container Docker em EC2 para o Amazon RDS, com backup e restore nativos (`.bak`) e o S3 como área de passagem.

## Etapas
| Etapa | O que foi feito | Comprovação |
|---|---|---|
| 1 | EC2 `sql-docker` com SQL Server em container | EC2 confirmada; container conforme relato do Lucas |
| 2 | SSH com chave `.pem`, liberado só para o IP do Lucas | Regra do SG confirmada |
| 3 | Túnel SSH da VM local até o SQL Server e restore no container | Relato do Lucas |
| 4 | Backup copiado para o bucket `sqlserver-docker-backup` | Relato do Lucas |
| 5 | RDS criado com option group de backup/restore | Confirmado: `in-sync` |
| 6 | Restore no RDS a partir do S3 | **Confirmado no log do RDS**, 29/12 às 15:06 |

```
2026-12-29 18:06:31.56 (UTC) Restore is complete on database 'AdventuredWorks'.  The database is now available.
```

O banco no RDS se chama `AdventuredWorks`, com um "d" a mais que os arquivos. As aplicações devem usar esse nome.

## Recursos (fonte de verdade dos nomes, ver CLAUDE.md 2.4)
| Tipo | Nome real | ID / ARN (resumido) | Terraform |
|---|---|---|---|
| EC2 (c7i-flex.large, us-east-1a) | `sql-docker` | `i-01a27b6795b468092` | import |
| SG da EC2 | `docker-sqlserver` | `sg-02ca49ce7cb8cebcc` | import |
| RDS (SQL Server Express 2019, db.t3.micro, us-east-1b) | `sqlserver-docker` | `db:sqlserver-docker` | import |
| SG do RDS | `docker-sql-rds` | `sg-0bf35d42465475beb` | import |
| Option group | `backuprestoresqlserver` | `og:backuprestoresqlserver` | import |
| Bucket S3 | `sqlserver-docker-backup` | `arn:aws:s3:::sqlserver-docker-backup` | só documentado |
| Role do restore | `role-option-group-rds-backup-restore` | `role/role-option-group-rds-backup-restore` | variável |
| Instance profile da EC2 | `role-acesso-full-S3` | `instance-profile/role-acesso-full-S3` | variável |
| Key pair | `missao-cloud-ssh2` | — | variável |

Arquivos de backup informados pelo Lucas: `AdventureWorks2019.bak` e `AdventureWorks-bkp291226.bak`.

## Comandos de referência
Túnel SSH, a partir da VM local (ajustar portas e caminho da chave):
```bash
ssh -i <chave.pem> -N -L <porta-local>:localhost:<porta-do-container> ec2-user@<ip-publico-da-ec2>
```

Restore nativo no RDS e acompanhamento (sintaxe padrão da AWS, não é cópia do que foi executado):
```sql
exec msdb.dbo.rds_restore_database
  @restore_db_name = '<banco>',
  @s3_arn_to_restore_from = 'arn:aws:s3:::sqlserver-docker-backup/<arquivo>.bak';

exec msdb.dbo.rds_task_status @db_name = '<banco>';
```

Verificação (N0):
```bash
aws ec2 describe-instances --instance-ids i-01a27b6795b468092 --query "Reservations[].Instances[].State.Name" --output text
aws rds describe-db-instances --db-instance-identifier sqlserver-docker --query "DBInstances[].[DBInstanceStatus,OptionGroupMemberships[0].Status]" --output text
aws rds download-db-log-file-portion --db-instance-identifier sqlserver-docker --log-file-name log/ERROR --starting-token 0 --output text | grep -i 'restore is complete'
```
O arquivo `log/ERROR` é rotacionado; depois de um tempo, a linha do restore passa para `log/ERROR.1` e seguintes.

## Como rodar o Terraform
```bash
cd labs/2026-12-29-docker-sql-server-no-rds/terraform
cp terraform.tfvars.example terraform.tfvars   # informar o IP real liberado no SSH
terraform init    # pouco disco: ver decisoes.md D1
terraform fmt -check && terraform validate
terraform plan    # pronto = 5 to import, 0 to add, 0 to change, 0 to destroy
```
- **State:** local, em `terraform/terraform.tfstate` na bia-dev-claude. Não é versionado e só existirá após um `apply`.
- `apply`, mesmo só para efetivar imports, é **N2**; `destroy` é **N3** e apagaria o banco sem snapshot final.

## Pendências
1. RDS sem backup automático (retenção 0). Hoje, a cópia de segurança são os `.bak`.
2. Trocar `AmazonS3FullAccess` da EC2 por acesso só ao bucket do lab.
3. Aplicar as tags do padrão (`Projeto`, `Ambiente`, `Owner`, `GerenciadoPor`).

## Não verificado
A role da bia-dev-claude não lê estes itens (AccessDenied), e o Lucas optou por seguir sem eles:
- configuração do bucket (acesso público, criptografia, versionamento) e seu conteúdo;
- trust e policies inline das duas roles;
- imagem, porta e versão do SQL Server no container;
- qual dos dois `.bak` foi restaurado no RDS.

## Documentos
- [arquitetura.md](arquitetura.md): topologia e fluxo da migração
- [decisoes.md](decisoes.md): D1 a D6 e desvios das rules
