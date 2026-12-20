# Decisões — Lab blue-green-deployment

Formato: contexto → decisão → alternativas → consequências.

## D1 — Provider AWS `~> 6.0` (desvio do modelo da skill)
- **Contexto:** o blue/green nativo do ECS (`deploymentConfiguration.strategy = BLUE_GREEN` e `advanced_configuration` no `load_balancer`) só existe no provider 6.x. O modelo da `/novo-lab` fixa `~> 5.0`.
- **Decisão:** usar `~> 6.0` neste lab.
- **Alternativas:** `~> 5.0`, em que o plan tentaria remover o blue/green do serviço.
- **Consequências:** a skill precisa ser ajustada para 6.x (pendência). O `init` instalou o provider aws v6.75.0.

## D2 — Recursos da stack CloudFormation só referenciados
- **Contexto:** o cluster `cluster-bia-alb`, o ASG e o capacity provider pertencem à stack `Infra-ECS-Cluster-cluster-bia-alb-ff935a86`, criada pelo wizard do console.
- **Decisão (Lucas, 2026-12-20):** usar data sources e não importar.
- **Alternativas:** importar tudo (dois donos para o mesmo recurso); importar e depois tirar da stack com `DeletionPolicy: Retain` (N3).
- **Consequências:** mudanças no cluster ou no ASG continuam pelo console/CloudFormation.

## D3 — Task definition fora do import
- **Contexto:** `task-def-bia-alb:27` tem `DB_PWD` em texto puro no `environment`. O `-generate-config-out` gravaria a senha no `generated.tf`, e manter `container_definitions` em código exigiria copiar a senha para um `tfvars`. As duas coisas violam a seção 5.3 do CLAUDE.md. Além disso, o pipeline cria uma revisão nova a cada deploy.
- **Decisão (Lucas, 2026-12-20):** só referenciar com `data "aws_ecs_task_definition"`. O serviço usa `ignore_changes = [task_definition]`.
- **Alternativas:** importar com a senha em `tfvars` ignorado (viola a 5.3); importar e passar `TF_VAR_db_password` no ambiente da sessão (a senha ainda vai para o state); migrar para `secrets` via SSM Parameter Store (fora do escopo da formação).
- **Consequências:** o Terraform do lab não descreve a task definition. Ela é rastreada pelo commit hash da imagem.

## D4 — Role do blue/green não importada (lacuna)
- **Contexto:** `iam:GetRole` dá AccessDenied para a `role-acesso-ssm`.
- **Decisão:** ARN em `var.blue_green_role_arn`, sem import.
- **Alternativas:** dar IAM read à role da instância (N3).
- **Consequências:** a trust policy e as permissões da role ficam sem evidência no repositório. Pedir print do console ao Lucas se for preciso.

## D5 — Listener HTTP:80 fixo em `tg-bia-b` (observação, sem mudança)
- **Contexto:** o ECS só troca as regras de produção e de teste do listener HTTPS. O HTTP:80 encaminha direto para `tg-bia-b`.
- **Decisão:** registrar e importar como está. Qualquer correção (redirect 80→443, por exemplo) vira plano N2 separado.
- **Consequências:** depois da próxima troca para `tg-bia-a`, o tráfego HTTP iria para um target group sem tasks.

## D6 — Tags e drift esperado
- **Contexto:** os recursos importados não têm `Projeto`/`Lab`/`GerenciadoPor`. O `ignore_changes = [tags]` não basta: o `default_tags` altera `tags_all`, e o plan mostrou update em 18 recursos. O blue/green também troca target group, pesos e revisão a cada deploy.
- **Decisão:**
  - `default_tags` controlado por `var.aplicar_default_tags`, **false** por padrão. Ligar = apply N2 de marcação, que depende de aprovação do Lucas.
  - `ignore_changes` em `tags` em todos os recursos.
  - No serviço, ignorar também `task_definition`, `desired_count` e `load_balancer`.
  - Ignorar o `default_action` do HTTPS e o `action` da regra de teste.
  - Atributos que só existem no Terraform e ficam null no import (`revoke_rules_on_delete`, `proxy_protocol_v2`, `lambda_multi_value_headers_enabled`, `wait_for_steady_state`) também ficam em `ignore_changes`, para não haver update sem efeito.
- **Alternativas:** default_tags sempre ligado, com plan "só tags" (critério da skill aceita, mas o import e a marcação viram um apply só).
- **Consequências:** `plan` = `21 to import, 0 to change`. O Terraform não detecta drift dos campos operados pelo ECS e pelo pipeline.

## D7 — Diferenças em relação às rules (só registro)
- Target groups `tg-bia-a`/`tg-bia-b`; a rule cita `tg-bia-alb` (que não prevê dois TGs).
- Container com `cpu` 512 e `memoryReservation` 225; a rule pede 1024 e 400.
- Descrições das regras de SG fora do padrão "acesso vindo de <sg>".
- Estratégia BLUE_GREEN com min 100% e max 200%; a rule pede rolling 50/100. É inerente ao objetivo do lab.
