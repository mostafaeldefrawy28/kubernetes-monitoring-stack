#!/usr/bin/env bash
set -euo pipefail

MINIKUBE_CPUS="${MINIKUBE_CPUS:-4}"
MINIKUBE_MEMORY="${MINIKUBE_MEMORY:-8192}"
MINIKUBE_DRIVER="${MINIKUBE_DRIVER:-docker}"

minikube start --cpus="$MINIKUBE_CPUS" --memory="$MINIKUBE_MEMORY" --driver="$MINIKUBE_DRIVER"
minikube addons enable ingress
kubectl rollout status deployment/ingress-nginx-controller --namespace ingress-nginx --timeout=180s
minikube addons enable metrics-server
kubectl rollout status deployment/metrics-server --namespace kube-system --timeout=180s

kubectl cluster-info
echo "Minikube environment is ready."
