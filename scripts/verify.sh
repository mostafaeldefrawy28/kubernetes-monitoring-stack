#!/usr/bin/env bash
set -euo pipefail

echo "Namespaces:"
kubectl get ns demo observability

echo
echo "Application:"
kubectl get pods,svc,ingress,hpa -n demo -o wide

echo
echo "Observability stack:"
kubectl get pods,svc -n observability -o wide

echo
echo "Recent warning events:"
kubectl get events -A --field-selector type=Warning --sort-by=.lastTimestamp | tail -20 || true

echo
echo "Prometheus targets can be checked at http://localhost:9090/targets after running scripts/port-forward.sh"
