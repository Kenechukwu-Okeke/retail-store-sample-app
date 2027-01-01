# Shared helpers for the demo scripts.
PROM=http://localhost:9090
prom_start() { kubectl -n monitoring port-forward svc/monitoring-kube-prometheus-prometheus 9090 >/dev/null 2>&1 & PROM_PF=$!; sleep 4; }
prom_stop() { kill "$PROM_PF" 2>/dev/null; }
prom() { curl -sG "$PROM/api/v1/query" --data-urlencode "query=$1"; }
# load_start NAME QPS DURATION : fortio pod outside the mesh, calling the site through the ingress gateway
load_start() {
  kubectl delete pod "$1" --ignore-not-found >/dev/null
  kubectl run "$1" --restart=Never --image=fortio/fortio -- \
    load -qps "$2" -c 8 -t "$3" -allow-initial-errors http://istio-ingress.istio-ingress/catalog >/dev/null
  kubectl wait --for=condition=Ready "pod/$1" --timeout=180s >/dev/null
}
# load_report NAME FILE : wait for the run to end and keep fortio's summary
load_report() {
  kubectl wait --for=jsonpath='{.status.phase}'=Succeeded "pod/$1" --timeout=30m >/dev/null
  kubectl logs "$1" | grep -E '^(Code|All done|Sockets used|# target|Response Header)|Ended after|qps=' | tee "$2"
}
