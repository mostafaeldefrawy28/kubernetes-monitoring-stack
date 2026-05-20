#!/usr/bin/env bash
set -euo pipefail

kubectl delete -k k8s/logging --ignore-not-found
kubectl delete -k k8s/monitoring --ignore-not-found
kubectl delete -k k8s/alerting --ignore-not-found
kubectl delete -k k8s/app --ignore-not-found

echo "Kubernetes resources removed. Delete the local cluster separately if desired:"
echo "  kind delete cluster --name observability-lab"
echo "  minikube delete"
