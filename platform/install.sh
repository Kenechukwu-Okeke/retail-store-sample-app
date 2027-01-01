#!/usr/bin/env bash
# Phase 1: install the platform on the current kube context.
set -euo pipefail
cd "$(dirname "$0")"
ISTIO=1.32.2
helm repo add istio https://blob.istio.io/istio-release/charts --force-update
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update
helm repo add argo https://argoproj.github.io/argo-helm --force-update
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ --force-update
helm repo update istio prometheus-community argo metrics-server

helm upgrade --install istio-base istio/base -n istio-system --create-namespace --version $ISTIO --wait
helm upgrade --install istiod istio/istiod -n istio-system --version $ISTIO -f istiod-values.yaml --wait --timeout 10m
helm upgrade --install istio-ingress istio/gateway -n istio-ingress --create-namespace --version $ISTIO \
  --set service.type=ClusterIP --wait --timeout 10m
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack -n monitoring --create-namespace \
  --version 97.3.1 -f monitoring-values.yaml --wait --timeout 15m
helm upgrade --install rollouts argo/argo-rollouts -n argo-rollouts --create-namespace --version 2.44.3 --wait --timeout 10m
helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system --version 3.14.0 \
  --set 'args={--kubelet-insecure-tls}' --wait --timeout 10m

kubectl create namespace store --dry-run=client -o yaml | kubectl apply -f -
kubectl label namespace store istio-injection=enabled --overwrite
