# Decisões — Lab bia-alb-com-deployment-canary

Formato: contexto → decisão → alternativas → consequências.

## D1 — Provider AWS `~> 6.0` (desvio do modelo da skill)
- **Contexto:** a `/novo-lab` fixa `~> 5.0`, que não descreve o canary nativo do ECS.
- **Decisão:** usar `~> 6.0`, com o mesmo lock do lab anterior.
- **Alternativas:** `~> 5.0`, sem representar a estratégia do serviço.
- **Consequências:** a skill continua precisando do ajuste para 6.x.

## D2 — Cluster só referenciado
- **Contexto:** o cluster pode pertencer a uma stack do CloudFormation criada pelo console. A role da instância não tem leitura do CloudFormation (AccessDenied), então isso não foi comprovado.
- **Decisão:** usar data source.
- **Alternativas:** importar, com risco de dois donos.
- **Consequências:** mudanças no cluster seguem pelo console.

## D3 — Task definition fora do import
- **Contexto:** `DB_PWD` está em texto puro. Importar gravaria a senha em código ou no state.
- **Decisão:** só citar a família; o serviço ignora `task_definition`.
- **Alternativas:** `secrets` via SSM Parameter Store (não adotado agora; Secrets Manager é vetado pelas rules).
- **Consequências:** a versão é rastreada pela revisão e pelo commit hash da imagem.

## D4 — Role do ECS e log group fora do import (lacunas)
- **Contexto:** a `role-acesso-ssm` não tem leitura de IAM nem `logs:ListTagsForResource`.
- **Decisão:** ARN da role em variável; log group só documentado.
- **Alternativas:** ampliar a role da instância (N3).
- **Consequências:** permissões da `ECS-role-de5e7d81` sem evidência no repositório. O log group não tem retenção definida e guarda logs indefinidamente.

## D5 — Tags e drift esperado
- **Contexto:** `default_tags` geraria update em recursos sem tags. O ECS troca pesos e revisão a cada deploy.
- **Decisão:** `aplicar_default_tags = false` e `ignore_changes` em `tags`, `task_definition`, `desired_count`, `load_balancer`, no `default_action` do HTTPS e no `action` da regra de teste.
- **Alternativas:** aceitar a marcação num apply N2.
- **Consequências:** o Terraform não detecta drift nesses campos.

## D6 — Diferenças em relação às rules (só registro)
- Fargate e estratégia CANARY 100/200; as rules pedem EC2 e rolling 50/100. É inerente ao objetivo.
- Task com 256 de CPU e 512 MB; as rules pedem 1024 e 400 MB no container.
- `deregistration_delay` de 300 s nos dois target groups; as rules pedem 30 s.
- Nomes `tg-bia-blue` e `tb-bia-green` (o prefixo `tb` parece erro de digitação; renomear exigiria recriar).
