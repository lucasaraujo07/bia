---
name: rca
description: Conduz um RCA (análise de causa raiz) blameless de um incidente da BIA só com evidência N0, linha do tempo, 5 Porquês, desenhos Mermaid e ações corretivas, no template docs/claude/templates/RCA.md.
argument-hint: "<descrição do incidente>" [lab]
disable-model-invocation: true
---

# /rca — análise de causa raiz

Entrada: **$ARGUMENTS**

- Descrição do incidente: `$0`
- Lab (opcional): `$1`. Se vier vazio, o incidente não está ligado a um lab.

Siga o roteiro abaixo **na ordem**. Esta skill **só lê**: nenhum comando que altere estado (AWS, git remoto, containers, banco).

## 1. Escopo

Antes de coletar, confirme três itens. Pergunte o que não tiver sido informado e **espere a resposta**:

1. **Sintoma**: o que foi observado (erro HTTP, task reiniciando, timeout no banco...).
2. **Horário aproximado** em America/Sao_Paulo, ou uma janela. Converta para UTC nos comandos (BRT = UTC−3).
3. **Lab afetado**: se houver, leia `labs/<lab>/README.md` para obter os nomes reais (cluster, service, task definition, repositório ECR, target group, RDS). Sem lab, levante com `aws ecs list-clusters` / `list-services` e confirme com o Lucas.

## 2. Coleta de evidência (somente N0)

Guarde cada saída relevante, resumida, com o comando que a gerou. Ela vai para a seção 5 do RCA.

**ECS**
```bash
aws ecs describe-services --cluster <cluster> --services <service> --query "services[].events[:30].[createdAt,message]" --output table
aws ecs describe-services --cluster <cluster> --services <service> --query "services[].deployments"
aws ecs list-tasks --cluster <cluster> --service-name <service> --desired-status STOPPED
aws ecs describe-tasks --cluster <cluster> --tasks <arns> --query "tasks[].[taskArn,lastStatus,stoppedAt,stoppedReason,containers[].[name,exitCode,reason]]"
```
Tasks paradas somem cerca de 1 h depois. Se a lista vier vazia, registre como lacuna.

**ALB**
```bash
aws elbv2 describe-target-groups --names <tg>
aws elbv2 describe-target-health --target-group-arn <arn>
```

**RDS**
```bash
aws rds describe-events --source-type db-instance --start-time <UTC> --end-time <UTC>
aws rds describe-db-instances --query "DBInstances[].[DBInstanceIdentifier,DBInstanceStatus]"
```

**Deploys e imagens**
```bash
git log --since=<data> --pretty='%h %ad %an %s' --date=iso
aws ecr describe-images --repository-name <repo-ecr> --query "sort_by(imageDetails,&imagePushedAt)[-10:].[imageTags,imagePushedAt]" --output table
aws ecs list-task-definitions --family-prefix <family> --sort DESC --max-items 5
aws ecs describe-task-definition --task-definition <family>:<rev> --query "taskDefinition.[revision,registeredAt,containerDefinitions[].image]"
```
Não exiba `environment`/`secrets` da task definition.

**CloudWatch Logs**
```bash
aws logs describe-log-groups --log-group-name-prefix /ecs/
aws logs filter-log-events --log-group-name <grupo> --start-time <epoch-ms> --end-time <epoch-ms> --filter-pattern '?ERROR ?Error ?ECONNREFUSED ?timeout'
```
Ao citar trechos de log, mascare qualquer dado sensível.

**CloudTrail**
```bash
aws cloudtrail lookup-events --start-time <UTC> --end-time <UTC> --lookup-attributes AttributeKey=EventSource,AttributeValue=ecs.amazonaws.com
```
Hoje a `role-acesso-ssm` recebe AccessDenied aqui (CLAUDE.md 2.1). Tente uma vez. Se falhar, trate como lacuna (etapa 3).

## 3. Lacunas

- AccessDenied, dado expirado ou fonte inexistente: registre a lacuna numa subseção **"Lacunas de evidência"** na seção 5 do RCA, com o comando, o erro e o impacto na análise.
- Peça ao Lucas a evidência pelo console (ex.: CloudTrail → Event history filtrado pela janela, ou a aba Events do serviço ECS) e diga exatamente o que procurar.
- **Nunca preencha lacuna com suposição.** Hipótese não confirmada fica marcada como *hipótese* e não entra na causa raiz.

## 4. Análise

- **Linha do tempo** em America/Sao_Paulo. Cada linha tem horário, evento e **fonte**: comando, log group ou console.
- Separe:
  - **Gatilho**: o que disparou o incidente.
  - **Causa raiz**: pelos 5 Porquês; cada "por quê" cita uma evidência.
  - **Fatores contribuintes**: o que piorou ou atrasou a detecção.
  - **O que funcionou bem.**
- **Blameless**: descreva sistemas, processos e decisões. Nunca culpe pessoas ("o deploy de 14:02 trocou a imagem", não "fulano subiu errado").
- Cada afirmação aponta para uma evidência da seção 5 ou para uma lacuna declarada.

## 5. Desenhos Mermaid

1. **Ponto de falha na topologia**: um `flowchart` com o caminho do usuário até o banco e o componente que falhou destacado (`classDef falha`).
2. **Linha do tempo**: um `timeline` ou `sequenceDiagram` com os eventos da etapa 4.

## 6. Entrega

**Credenciais: nunca no RCA.** Este repositório é público, e um RCA anterior vazou a senha do RDS ao colar um CHAT_LOG (alerta do GitGuardian, commit `8e45460`).
- Antes de gravar, mascare como `****` todo valor de senha, token, connection string ou variável sensível (`DB_PWD`, `PGPASSWORD`, `*_PASSWORD`, `*_SECRET`, `postgres://user:senha@`) vindo de logs, chats, `environment` ou saídas de comando. Nomes de variáveis podem ficar, valores não.
- Não anexe chats ou logs brutos. Cite só o trecho necessário, já mascarado.
- Antes da entrega, varra o arquivo: `gitleaks dir <arquivo> --no-banner` e `grep -nEi '(pwd|pass(word)?|secret|token)\s*[:=]\s*[^*[:space:]]|://[^:/ ]+:[^@ ]+@' <arquivo>`. Os dois precisam voltar vazios.

- Siga exatamente `docs/claude/templates/RCA.md`.
- Slug: `TZ=America/Sao_Paulo date +%F` + título curto em kebab-case.
- Com lab: `labs/<lab>/rca/AAAA-MM-DD-<slug>.md`. Sem lab: `docs/rca/AAAA-MM-DD-<slug>.md`.
- Gravar o arquivo é N1: mostre o rascunho e aguarde APROVADO. Commit e PR seguem o protocolo.

## 7. Ações corretivas

Tabela da seção 7 do template. Cada ação tem **tipo** (prevenir, detectar ou mitigar), **dono** e **prazo** (data absoluta).

Qualquer correção na infraestrutura (SG, task definition, IAM, alarme, pipeline) vira um **plano N1–N3 separado**, no formato da seção 5.2 do CLAUDE.md. **Nunca é executada dentro desta skill.**
