#!/usr/bin/env bash
set -euo pipefail

if ! command -v kind >/dev/null 2>&1 && [[ -x /tmp/kind ]]; then
  PATH="/tmp:$PATH"
fi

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

echo "Installing Metrics Server for HPA metrics..."
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl -n kube-system patch deployment metrics-server --type='strategic' -p='{"spec":{"template":{"spec":{"containers":[{"name":"metrics-server","args":["--cert-dir=/tmp","--secure-port=10250","--kubelet-preferred-address-types=InternalIP,ExternalIP,Hostname","--kubelet-use-node-status-port","--metric-resolution=15s","--kubelet-insecure-tls"]}]}}}}'
kubectl rollout status deployment/metrics-server \
  --namespace kube-system \
  --timeout=180s

echo "Kind environment is ready."
