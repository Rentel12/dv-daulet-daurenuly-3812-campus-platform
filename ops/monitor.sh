#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update
helm repo add grafana https://grafana.github.io/helm-charts --force-update
helm repo update
helm upgrade --install dv-daulet-daurenuly-3812-metrics prometheus-community/kube-prometheus-stack -n dv-daulet-daurenuly-3812-repairs -f monitoring/stack.yaml --wait --timeout 10m
helm upgrade --install dv-daulet-daurenuly-3812-loki grafana/loki --version 6.30.1 -n dv-daulet-daurenuly-3812-repairs -f monitoring/loki.yaml
helm upgrade --install dv-daulet-daurenuly-3812-alloy grafana/alloy -n dv-daulet-daurenuly-3812-repairs -f monitoring/alloy.yaml
kubectl -n dv-daulet-daurenuly-3812-repairs apply -f monitoring/resources.yaml
kubectl -n dv-daulet-daurenuly-3812-repairs create configmap dv-daulet-daurenuly-3812-dashboard --from-file=monitoring/dorm.json --dry-run=client -o yaml | kubectl apply -f -
kubectl -n dv-daulet-daurenuly-3812-repairs label configmap dv-daulet-daurenuly-3812-dashboard grafana_dashboard=1 --overwrite
