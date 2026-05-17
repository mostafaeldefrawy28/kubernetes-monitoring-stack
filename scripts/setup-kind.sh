#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-observability-lab}"

if kind get clusters | grep -qx "$CLUSTER_NAME"; then
  echo "Kind cluster '$CLUSTER_NAME' already exists."
else
  kind create cluster --name "$CLUSTER_NAME" --config k8s/kind-config.yaml
fi

kubectl cluster-info --context "kind-${CLUSTER_NAME}"

echo "Waiting for Kind node to be ready..."
kubectl wait node --all \
  --for=condition=Ready \
  --timeout=180s

echo "Installing NGINX Ingress Controller for Kind..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.2/deploy/static/provider/kind/deploy.yaml
kubectl rollout status deployment/ingress-nginx-controller \
  --namespace ingress-nginx \
  --timeout=180s

echo "Kind environment is ready."
