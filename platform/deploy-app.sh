#!/usr/bin/env bash
# Phase 2: catalog 1.6.2 plus blue and green UI releases, using the repo's charts unchanged.
set -euo pipefail
cd "$(dirname "$0")/.."
kubectl apply -f platform/podmonitor.yaml
kubectl apply -n store -f platform/traffic.yaml
helm upgrade --install catalog src/catalog/chart -n store --set image.tag=1.6.2 --set replicaCount=2
for c in blue:default green:green; do
  helm upgrade --install "ui-${c%:*}" src/ui/chart -n store --set replicaCount=2 --set image.tag=1.6.3 \
    --set app.theme="${c#*:}" --set app.endpoints.catalog=http://catalog-svc:80
done
for d in catalog ui-blue ui-green; do kubectl -n store rollout status "deploy/$d" --timeout=10m; done
