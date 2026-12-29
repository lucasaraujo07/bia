# Decisões — Lab docker-sql-server-no-rds

Formato: contexto → decisão → alternativas → consequências.

D1 a D6 são decisões da documentação e do Terraform. As de montagem do ambiente foram tomadas pelo Lucas antes deste registro.

## D1 — Provider AWS `~> 6.0`, reaproveitado
- **Contexto:** o provider ocupa 777 MB, e a bia-dev-claude tinha 830 MB livres.
- **Decisão:** usar `~> 6.0` (6.75.0), como nos labs anteriores, e iniciar com o provider já baixado:
  ```bash
  terraform init -plugin-dir=/home/ec2-user/bia/labs/2026-12-27-bia-alb-com-deployment-canary/terraform/.terraform/providers
  ```
- **Alternativas:** `~> 5.0`, sugerido pela skill, que exigiria outro download.
- **Consequências:** nesta máquina, apagar o `.terraform` do lab de 27/12 obriga a refazer o `init` aqui.

## D2 — Importar só o que foi lido na AWS
- **Contexto:** EC2, SGs, option group e RDS são legíveis pela role da máquina.
- **Decisão:** importar esses 5 recursos. VPC, subnet e key pair entram como variáveis.
- **Alternativas:** importar também a VPC default, compartilhada com todos os labs.
- **Consequências:** um `destroy` deste lab não atinge a rede dos demais.

## D3 — Bucket e IAM fora do import
- **Contexto:** leitura de S3 e de IAM retorna AccessDenied.
- **Decisão:** bucket só documentado; role e instance profile em variáveis.
- **Alternativas:** ampliar a `role-acesso-ssm`, que é compartilhada com a bia-dev (N3).
- **Consequências:** o Terraform não recria o ambiente inteiro. Bucket e roles precisam existir antes.

## D4 — `default_tags` desligado
- **Contexto:** ligado, o plan marca alteração de tags nos recursos importados.
- **Decisão:** variável `aplicar_default_tags = false`.
- **Alternativas:** `ignore_changes` em tags, que esconderia a pendência; ou aplicar já (N2).
- **Consequências:** plan sem mudanças; os recursos seguem sem as tags do padrão até um `apply` aprovado.

## D5 — IP do SSH fora do repositório
- **Contexto:** o repositório é público, e a regra do SG contém o IP pessoal do Lucas.
- **Decisão:** variável `ssh_cidr` sem default, com valor real só no `terraform.tfvars`, ignorado pelo git. A validação aceita apenas `/32`.
- **Alternativas:** IP no código, ou acesso por SSM, sem porta aberta.
- **Consequências:** sem o `terraform.tfvars`, o plan pede o valor. Um IP diferente aparece como mudança no SG.

## D6 — Senha e user data fora do código
- **Contexto:** a AWS não devolve a senha do RDS. O user data da EC2 difere do script do repositório e pode conter senha.
- **Decisão:** não declarar a senha; ignorar `user_data` no Terraform, sem copiar o conteúdo.
- **Alternativas:** Secrets Manager, que as rules deixam para um estágio posterior.
- **Consequências:** recriar a EC2 ou o RDS por este código exige informar os dois antes. `associate_public_ip_address` também é ignorado, porque muda com a EC2 parada e forçaria a recriação dela.

## Desvios das rules
- Cenário fora dos três das rules, e nomes sem o prefixo `bia`.
- Novo RDS criado; as rules pedem reaproveitar o existente. É inerente ao objetivo: o banco atual é PostgreSQL.
- Acesso por SSH na porta 22, restrito a um IP; o padrão do projeto é SSM.
- Regra de entrada do `docker-sql-rds` sem a descrição "acesso vindo de docker-sqlserver".
- EC2 c7i-flex.large; as rules pedem t3.micro, que tem 1 GB de RAM. O SQL Server exige pelo menos 2 GB.
