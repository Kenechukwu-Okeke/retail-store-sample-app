#!/usr/bin/env bash
# Phase 3: strict mTLS plus an authorization policy, with proof of both the refusal and the working site.
cd "$(dirname "$0")/.."
kubectl apply -n store -f security.yaml
sleep 15
{
  echo "\$ curl from a pod outside the mesh (namespace default) -> expect failure"
  kubectl run probe -n default --restart=Never --image=curlimages/curl -- \
    curl -sS -m 10 -w 'HTTP %{http_code}\n' http://catalog-svc.store/catalog/products >/dev/null
  kubectl -n default wait --for=jsonpath='{.status.phase}'=Failed pod/probe --timeout=120s >/dev/null
  kubectl -n default logs probe
  kubectl -n default delete pod probe >/dev/null
  echo; echo "\$ curl from a pod inside the mesh with the wrong service account -> expect 403"
  kubectl -n store run probe-mesh --restart=Never --image=curlimages/curl --command -- sleep 120 >/dev/null
  kubectl -n store wait --for=condition=Ready pod/probe-mesh --timeout=120s >/dev/null
  kubectl -n store exec probe-mesh -c probe-mesh -- curl -sS -m 10 -w '\nHTTP %{http_code}\n' http://catalog-svc/catalog/products
  kubectl -n store delete pod probe-mesh --now >/dev/null
  echo; echo "\$ the site through the ingress gateway -> expect 200"
  kubectl -n istio-ingress port-forward svc/istio-ingress 8080:80 >/dev/null 2>&1 & pf=$!; sleep 4
  curl -sS -o /dev/null -w 'HTTP %{http_code} /catalog\n' http://localhost:8080/catalog
  kill $pf
} 2>&1 | tee evidence/03-mtls/mtls.txt
