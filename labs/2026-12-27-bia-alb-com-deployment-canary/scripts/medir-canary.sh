#!/bin/bash
# Mede a divisão de tráfego do canary (somente leitura). Uso: medir-canary.sh [minutos] [amostras por rodada]
MIN=${1:-15}; N=${2:-50}
URL=https://formacao.lucasaraujoesilva.com.br/
LISTENER=arn:aws:elasticloadbalancing:us-east-1:926827998400:listener/app/bia-alb/0a9353d96dae0a3a/543d02a6505b23d0
FIM=$((SECONDS + MIN*60))
while [ $SECONDS -lt $FIM ]; do
  PESOS=$(aws elbv2 describe-rules --listener-arn $LISTENER \
    --query "Rules[?IsDefault].Actions[0].ForwardConfig.TargetGroups[].[TargetGroupArn,Weight]" --output text |
    awk '{split($1,a,"/"); printf "%s=%s ",a[2],$2}')
  echo "$(date -u +%T) pesos ALB: $PESOS"
  for i in $(seq $N); do
    R=$(curl -s -m 5 -w '\n%{http_code}' "$URL"); C=${R##*$'\n'}
    V=$(grep -oE 'assets/index-[A-Za-z0-9_-]+\.(js|css)' <<<"$R" | sort -u | sed 's#assets/index-##' | paste -sd' ')
    echo "HTTP $C ${V:-sem-assets}"
  done | sort | uniq -c | awk -v n=$N '{c=$1; $1=""; printf "   %5.1f%% (%d)%s\n",100*c/n,c,$0}'
  sleep 5
done
