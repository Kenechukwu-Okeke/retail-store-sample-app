#!/usr/bin/env bash
# Phase 5: manual canary 1.6.2 -> 1.6.3 at 10, 20, 50 and 100 percent.
set -eo pipefail
cd "$(dirname "$0")/.."; . demos/lib.sh
out=evidence/05-canary; : > $out/split.txt
helm upgrade --install catalog-v2 ../src/catalog/chart -n store --set image.tag=1.6.3 --set replicaCount=2 --set app.persistence.secret.create=false >/dev/null
kubectl -n store rollout status deploy/catalog-v2 --timeout=10m
kubectl apply -n store -f canary-manual.yaml
prom_start
load_start load-canary 30 8m
for w in 10 20 50 100; do
  kubectl -n store patch vs catalog-svc --type=json -p="[
    {\"op\":\"replace\",\"path\":\"/spec/http/0/route/0/weight\",\"value\":$((100-w))},
    {\"op\":\"replace\",\"path\":\"/spec/http/0/route/1/weight\",\"value\":$w}]" >/dev/null
  sleep 100
  { echo "== weight to v2: $w% (measured over the last 60s, requests/second per pod)"
    prom 'sum by (pod) (rate(istio_requests_total{reporter="destination",destination_service_name="catalog-svc"}[1m]))' |
      jq -r '.data.result[] | "\(.metric.pod) \(.value[1]|tonumber*100|round/100)"' | sort
    prom 'sum(rate(istio_requests_total{reporter="destination",destination_service_name="catalog-svc",pod=~"catalog-v2-.*"}[1m])) / sum(rate(istio_requests_total{reporter="destination",destination_service_name="catalog-svc"}[1m]))' |
      jq -r '.data.result[0].value[1] // "0" | "share on v2: \(tonumber*1000|round/10)%"'
  } | tee -a $out/split.txt
done
load_report load-canary $out/fortio.txt
demos/screenshot.sh "$PROM/graph?g0.expr=sum%20by%20(pod)%20(rate(istio_requests_total%7Breporter%3D%22destination%22%2Cdestination_service_name%3D%22catalog-svc%22%7D%5B1m%5D))&g0.tab=0&g0.range_input=10m" $out/prometheus-split.png
prom_stop
# hand back to v1 before removing v2
kubectl -n store patch vs catalog-svc --type=json -p='[{"op":"replace","path":"/spec/http/0/route/0/weight","value":100},{"op":"replace","path":"/spec/http/0/route/1/weight","value":0}]'
sleep 20
helm uninstall catalog-v2 -n store
