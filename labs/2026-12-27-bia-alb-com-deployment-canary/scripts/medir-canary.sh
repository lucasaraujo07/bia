#!/bin/bash
# Acompanha um deploy canary do ECS: fase atual e divisão do tráfego nas duas URLs.
# Somente leitura. Pode ser iniciado antes ou durante o deploy; encerra sozinho no final.
#
# Uso: medir-canary.sh [minutos máx.] [acessos por rodada na produção]     (padrão: 30 50)
# Intervalo entre medições: 20 s (INTERVALO=10 medir-canary.sh para mudar). A troca de fase é vista em ~1 s.
# Rever um deploy já encerrado: DEPLOY=<arn do service deployment> medir-canary.sh
# Também acessa /api/tarefas na produção (N_API=20 por rodada, 2 por vez) para alimentar o alarme de 5XX do rollback.
# N_API=0 desliga. Só na produção: erros na URL de teste disparariam o alarme antes do canary.
# Saída: 0 = deploy concluído | 1 = falhou, parou ou voltou | 2 = tempo esgotado | 3 = erro de consulta
export TZ=${TZ:-America/Sao_Paulo}
CLUSTER=${CLUSTER:-cluster-bia-canary}
SERVICO=${SERVICO:-service-bia-alb-canary}
URL_PROD=${URL_PROD:-https://formacao.lucasaraujoesilva.com.br/}
URL_TESTE=${URL_TESTE:-https://formacao-test.lucasaraujoesilva.com.br/}
URL_API=${URL_API:-${URL_PROD%/}/api/tarefas}; N_API=${N_API:-20}
ALARME=${ALARME:-bia-alb-canary-5xx}; LIMITE_5XX=${LIMITE_5XX:-5}
MIN=${1:-30}; N_PROD=${2:-50}; N_TESTE=${N_TESTE:-10}; INTERVALO=${INTERVALO:-20}

if [ -t 1 ]; then NEG=$'\e[1m'; VERDE=$'\e[32m'; VERM=$'\e[31m'; AMAR=$'\e[33m'; FIM=$'\e[0m'; fi
hora() { date +%T; }
mmss() { printf '%02d:%02d' $(($1 / 60)) $(($1 % 60)); }

# ---------- consultas na AWS
ultimo_deploy() {
  aws ecs list-service-deployments --cluster "$CLUSTER" --service "$SERVICO" \
    --query "serviceDeployments[0].[serviceDeploymentArn,status]" --output text
}
# "task-def:revisão (imagem:tag)" e target group de uma revisão do serviço
dados_revisao() {
  aws ecs describe-service-revisions --service-revision-arns "$1" --output json |
    jq -r '.serviceRevisions[0] | "\(.taskDefinition | split("/")[-1]) (\(.containerImages[0].image // "?" | split("/")[-1]))|\(.resolvedConfiguration.loadBalancers[0].targetGroupArn // "")"'
}
# Percentual do target group $2 na regra $1
peso() {
  jq -r --arg r "$1" --arg t "$2" '[.Rules[] | select(.RuleArn == $r) | .Actions[] | select(.Type == "forward") | .ForwardConfig.TargetGroups[]]
    | (map(.Weight) | add // 0) as $s | (map(select(.TargetGroupArn == $t) | .Weight) | add // 0) as $w
    | if $s == 0 then 0 else ($w * 100 / $s | round) end' <<<"$REGRAS"
}

# ---------- medição real: a versão é reconhecida pelos arquivos JS/CSS da página
um_acesso() {
  local r c f
  r=$(curl -s -m 5 -w '\n%{http_code}' "$1"); c=${r##*$'\n'}
  if [ "$c" != 200 ]; then echo "HTTP_$c"; return; fi
  f=$(grep -oE 'assets/index-[A-Za-z0-9_-]+\.(js|css)' <<<"$r" | sort -u | paste -sd+)
  echo "${f:-sem-assets}"
}
export -f um_acesso
amostra() { seq "$2" | xargs -P 5 -I{} bash -c 'um_acesso "$1"' _ "$1"; }
# ---------- /api/tarefas: poucos acessos por vez, porque a API abre uma conexão no banco a cada requisição
HIST_5XX=()
medir_api() {
  local total erros outros cod h soma=0 novo=() cor=$VERDE alarme
  [ "$N_API" -gt 0 ] || return
  cod=$(seq "$N_API" | xargs -P 2 -I{} curl -s -o /dev/null -m 10 -w '%{http_code}\n' "$URL_API")
  total=$(grep -c . <<<"$cod"); erros=$(grep -c '^5' <<<"$cod"); outros=$(grep -vc '^[25]' <<<"$cod")
  # soma dos 5XX vistos nos últimos 60 s
  HIST_5XX+=("$SECONDS:$erros")
  for h in "${HIST_5XX[@]}"; do
    [ $((SECONDS - ${h%%:*})) -lt 60 ] && { novo+=("$h"); soma=$((soma + ${h##*:})); }
  done
  HIST_5XX=("${novo[@]}")
  [ "$soma" -gt 0 ] && cor=$AMAR; [ "$soma" -gt "$LIMITE_5XX" ] && cor=$VERM
  alarme=$(aws cloudwatch describe-alarms --alarm-names "$ALARME" --query 'MetricAlarms[0].StateValue' --output text 2>/dev/null)
  case "$alarme" in OK) alarme="$VERDE$alarme$FIM" ;; ALARM) alarme="$NEG$VERM$alarme$FIM" ;; None | "") alarme="não encontrado" ;; esac
  printf '  tarefas  5XX: %d de %d (%d%%)' "$erros" "$total" $(((erros * 200 + total) / (2 * total)))
  [ "$outros" -gt 0 ] && printf ' · outras falhas: %d' "$outros"
  printf ' · %súltimo minuto: %d (dispara acima de %d)%s · alarme: %s\n' "$cor" "$soma" "$LIMITE_5XX" "$FIM" "$alarme"
}
# Imprime a assinatura se todas as respostas foram 200 e da mesma versão
unica() { [ "$(sort -u <<<"$1" | wc -l)" = 1 ] && [[ $1 != HTTP_* ]] && head -1 <<<"$1"; }
# Aprende a assinatura de cada versão quando uma URL está 100% nela
aprender() {
  local f
  [ "$P_NOVA" = 0 ] && f=$(unica "$A_PROD") && FP_ATUAL=$f
  [ "$S_NOVA" = 100 ] && f=$(unica "$A_TESTE") && FP_NOVA=$f
  [ "$P_NOVA" = 100 ] && f=$(unica "$A_PROD") && FP_NOVA=$f
}
resumo() {
  local total nova ok erros
  total=$(grep -c . <<<"$1"); ok=$(grep -vc '^HTTP_' <<<"$1")
  erros=$(grep '^HTTP_' <<<"$1" | sort | uniq -c | awk '{printf " %s×%s", $1, $2}')
  if [ "$IGUAIS" = 1 ]; then printf 'mesmo front nas duas versões, valem os pesos'
  else
    nova=0; [ -n "$FP_NOVA" ] && nova=$(grep -cxF -- "$FP_NOVA" <<<"$1")
    printf 'atual %d%% · nova %d%%' $((((ok - nova) * 200 + total) / (2 * total))) $(((nova * 200 + total) / (2 * total)))
  fi
  if [ -n "$erros" ]; then printf ' · %sERROS:%s%s' "$VERM" "$erros" "$FIM"; else printf ' · %s sem erros' "$total acessos"; fi
}
barra() { # 20 posições: █ = nova, ░ = atual
  local i n=$(($1 / 5)); for i in $(seq 20); do [ "$i" -le "$n" ] && printf '█' || printf '░'; done
}

# ---------- fases do deploy (nomes oficiais do ECS: lifecycleStage)
FASES=(SCALE_UP TEST_TRAFFIC_SHIFT PRODUCTION_TRAFFIC_SHIFT BAKE_TIME CLEAN_UP)
declare -A DURACAO
definir_fase() {
  case "$STATUS" in ROLLBACK* | STOP*) FASE=$STATUS; return ;; esac
  case "$ETAPA" in
    SCALE_UP | TEST_TRAFFIC_SHIFT | PRODUCTION_TRAFFIC_SHIFT | BAKE_TIME | CLEAN_UP) FASE=$ETAPA ;;
    POST_*) FASE=${ETAPA#POST_} ;; # etapas de hook contam na fase a que pertencem
    *) FASE=PREPARANDO ;;
  esac
}
descrever_fase() {
  case "$FASE" in
    PREPARANDO) echo "deploy criado, antes de subir as tasks" ;;
    SCALE_UP) echo "subindo as tasks da versão nova" ;;
    TEST_TRAFFIC_SHIFT) echo "URL de teste passa para a versão nova" ;;
    PRODUCTION_TRAFFIC_SHIFT) echo "produção passa para a versão nova, começando pelo canary" ;;
    BAKE_TIME) echo "100% na versão nova, com a antiga ainda no ar" ;;
    CLEAN_UP) echo "removendo as tasks da versão antiga" ;;
    ROLLBACK*) echo "voltando para a versão atual" ;;
    STOP*) echo "parando o deploy" ;;
  esac
}
# ✔ concluída · ✖ interrompida · ▶ em andamento · ○ pendente · – não observada
trilha() {
  local f i pos=-1 t=""
  for i in "${!FASES[@]}"; do [ "${FASES[$i]}" = "$FASE" ] && pos=$i; done
  for i in "${!FASES[@]}"; do
    f=${FASES[$i]}
    if [ "$f" = "$FASE" ]; then t+="${NEG}▶ $f${FIM}  "
    elif [ "$f" = "$INTERROMPIDA" ]; then t+="${VERM}✖ $f${FIM}  "
    elif [ -n "${DURACAO[$f]}" ]; then t+="✔ $f  "
    elif [ "$i" -lt "$pos" ]; then t+="– $f  "
    else t+="○ $f  "; fi
  done
  echo "  $t"
}
fechar_fase() { [ -n "$FASE_ANT" ] && DURACAO[$FASE_ANT]=$((${DURACAO[$FASE_ANT]:-0} + SECONDS - T_FASE)); }
abrir_fase() {
  fechar_fase; [ -n "$FASE_ANT" ] && VISTA_DESDE_INICIO=1
  case "$FASE" in ROLLBACK* | STOP*) INTERROMPIDA=${INTERROMPIDA:-$FASE_ANT} ;; esac
  FASE_ANT=$FASE; T_FASE=$SECONDS
  printf '\n%s=== %s %s ===%s %s\n' "$NEG$AMAR" "$(hora)" "$FASE" "$FIM" "$(descrever_fase)"
  trilha
}
# Entre as medições, consulta só a fase a cada ~1 s, para não perder as curtas
esperar() {
  local ate=$((T_MEDIDA + INTERVALO)) x
  while [ $SECONDS -lt $ate ]; do
    sleep 1
    x=$(aws ecs describe-service-deployments --service-deployment-arns "$ARN" \
      --query "serviceDeployments[0].[status,lifecycleStage]" --output text) || continue
    [ -z "$x" ] && continue
    read -r STATUS ETAPA <<<"$x"; [ "$ETAPA" = None ] && ETAPA=""
    terminou "$STATUS" && return
    definir_fase; [ "$FASE" != "$FASE_ANT" ] && { abrir_fase; return; }
  done
}

# ---------- espera um deploy em andamento
LIMITE=$((SECONDS + MIN * 60))
if [ -n "$DEPLOY" ]; then ARN=$DEPLOY; STATUS=INFORMADO; else read -r ARN STATUS < <(ultimo_deploy); fi
[[ $ARN == arn:* ]] || { echo "Não consegui consultar $SERVICO em $CLUSTER."; exit 3; }
ANTERIOR=$ARN
terminou() { case "$1" in SUCCESSFUL | STOPPED | ROLLBACK_SUCCESSFUL | ROLLBACK_FAILED) return 0 ;; esac; return 1; }
if terminou "$STATUS"; then
  echo "$(hora) Nenhum deploy em andamento (último: $STATUS). Aguardando um novo por até $MIN min..."
  while [ "$ARN" = "$ANTERIOR" ] || [[ $ARN != arn:* ]]; do
    [ $SECONDS -ge $LIMITE ] && { echo "$(hora) Tempo esgotado: nenhum deploy começou."; exit 2; }
    sleep 5; read -r ARN STATUS < <(ultimo_deploy)
  done
fi

RULES=$(aws ecs describe-services --cluster "$CLUSTER" --services "$SERVICO" \
  --query "services[0].loadBalancers[0].[advancedConfiguration.productionListenerRule,advancedConfiguration.testListenerRule,targetGroupArn,advancedConfiguration.alternateTargetGroupArn]" --output text)
read -r R_PROD R_TESTE TG1 TG2 <<<"$RULES"
[[ $R_PROD == arn:* && $R_TESTE == arn:* ]] || { echo "Não encontrei as regras de produção e teste do serviço."; exit 3; }

# ---------- acompanhamento
IGUAIS=0; FASE_ANT=""; T_FASE=$SECONDS; VISTA_DESDE_INICIO=0
while :; do
  T_MEDIDA=$SECONDS
  D=$(aws ecs describe-service-deployments --service-deployment-arns "$ARN" --output json)
  REGRAS=$(aws elbv2 describe-rules --rule-arns "$R_PROD" "$R_TESTE" --output json)
  if [ -z "$D" ] || [ -z "$REGRAS" ]; then
    echo "$(hora) Falha ao consultar a AWS, tentando de novo..."
    [ $SECONDS -ge $LIMITE ] && exit 3
    sleep 5; continue
  fi
  IFS='|' read -r STATUS ETAPA MOTIVO INICIO CANARY BAKE REV_NOVA T_NOVA REV_ATUAL T_ATUAL < <(jq -r '.serviceDeployments[0] |
    [.status, .lifecycleStage // "", (.statusReason // "" | gsub("[|\n]"; " ")), (.startedAt // .createdAt),
     ((.deploymentConfiguration.canaryConfiguration.canaryBakeTimeInMinutes // 0) * 60), ((.deploymentConfiguration.bakeTimeInMinutes // 0) * 60),
     .targetServiceRevision.arn // "", "\(.targetServiceRevision.runningTaskCount // 0)/\(.targetServiceRevision.requestedTaskCount // 0)",
     .sourceServiceRevisions[0].arn // "", "\(.sourceServiceRevisions[0].runningTaskCount // 0)/\(.sourceServiceRevisions[0].requestedTaskCount // 0)"]
    | map(tostring) | join("|")' <<<"$D")

  if [ -z "$NOME_NOVA" ] && [ -n "$REV_NOVA" ]; then
    IFS='|' read -r NOME_NOVA _ < <(dados_revisao "$REV_NOVA")
    NOME_ATUAL="nenhuma (primeiro deploy)"; [ -n "$REV_ATUAL" ] && IFS='|' read -r NOME_ATUAL _ < <(dados_revisao "$REV_ATUAL")
    echo "$(hora) ${NEG}Deploy iniciado às $(date -d "$INICIO" +%T)${FIM}"
    echo "         atual: $NOME_ATUAL"
    echo "         nova:  $NOME_NOVA"
  fi
  # Target group da versão nova: informado pelo ECS; até lá, o que está sem tráfego de produção
  if [ -z "$TG_NOVA" ]; then
    IFS='|' read -r _ TG_NOVA < <(dados_revisao "$REV_NOVA")
    [ -n "$TG_NOVA" ] && TG_USO=$TG_NOVA
    if [ -z "$TG_USO" ]; then [ "$(peso "$R_PROD" "$TG1")" -ge 50 ] && TG_USO=$TG2 || TG_USO=$TG1; fi
  fi
  P_NOVA=$(peso "$R_PROD" "$TG_USO"); S_NOVA=$(peso "$R_TESTE" "$TG_USO")

  terminou "$STATUS" && break
  definir_fase
  [ "$FASE" != "$FASE_ANT" ] && abrir_fase

  A_PROD=$(amostra "$URL_PROD" "$N_PROD"); A_TESTE=$(amostra "$URL_TESTE" "$N_TESTE")
  aprender
  if [ -n "$FP_NOVA" ] && [ "$FP_NOVA" = "$FP_ATUAL" ]; then IGUAIS=1; else IGUAIS=0; fi

  NA_FASE=$((SECONDS - T_FASE)); TEMPO="$FASE há $(mmss $NA_FASE)"; ESTIMADO=0
  case "$FASE" in
    PRODUCTION_TRAFFIC_SHIFT) if [ "$P_NOVA" -lt 100 ]; then ESTIMADO=$CANARY; TEMPO+=" (canary em $P_NOVA%)"; else TEMPO+=" (100%)"; fi ;;
    BAKE_TIME) ESTIMADO=$BAKE ;;
  esac
  if [ "$ESTIMADO" -gt 0 ] && [ $VISTA_DESDE_INICIO = 1 ]; then
    [ $NA_FASE -lt "$ESTIMADO" ] && TEMPO+=", faltam ~$(mmss $((ESTIMADO - NA_FASE)))" || TEMPO+=", concluindo"
  fi
  echo "$(hora) $TEMPO · total $(mmss $(($(date +%s) - $(date -d "$INICIO" +%s)))) · tasks: atual $T_ATUAL, nova $T_NOVA"
  printf '  produção [%s] atual %3d%% · nova %3d%%  | medido: %s\n' "$(barra "$P_NOVA")" $((100 - P_NOVA)) "$P_NOVA" "$(resumo "$A_PROD")"
  printf '  teste    [%s] atual %3d%% · nova %3d%%  | medido: %s\n' "$(barra "$S_NOVA")" $((100 - S_NOVA)) "$S_NOVA" "$(resumo "$A_TESTE")"
  medir_api

  [ $SECONDS -ge $LIMITE ] && { echo "$(hora) Tempo esgotado; o deploy continua em andamento."; exit 2; }
  esperar
done

# ---------- resultado
fechar_fase
A_PROD=$(amostra "$URL_PROD" "$N_PROD"); A_TESTE=$(amostra "$URL_TESTE" "$N_TESTE")
aprender
COR=$VERM; COD=1; [ "$STATUS" = SUCCESSFUL ] && { COR=$VERDE; COD=0; }
printf '\n%s=== FIM: %s ===%s\n' "$NEG$COR" "$STATUS" "$FIM"
[ -n "$MOTIVO" ] && echo "motivo: $MOTIVO"
echo "produção: atual $((100 - P_NOVA))% · nova $P_NOVA%  | $(resumo "$A_PROD")"
echo "teste:    atual $((100 - S_NOVA))% · nova $S_NOVA%  | $(resumo "$A_TESTE")"
medir_api
echo "duração observada de cada fase:"
for f in "${FASES[@]}"; do
  [ -n "${DURACAO[$f]}" ] && echo "  $(mmss "${DURACAO[$f]}")  $f" || echo "  --:--  $f (não observada)"
done
exit $COD
