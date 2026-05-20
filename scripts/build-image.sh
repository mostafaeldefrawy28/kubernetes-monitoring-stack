#!/usr/bin/env bash
set -euo pipefail

IMAGE="${IMAGE:-observability-demo:1.0.0}"
KIND_CLUSTER="${KIND_CLUSTER:-observability-lab}"

docker build -f docker/Dockerfile -t "$IMAGE" .

if command -v kind >/dev/null 2>&1 && kind get clusters | grep -qx "$KIND_CLUSTER"; then
  kind load docker-image "$IMAGE" --name "$KIND_CLUSTER"
  echo "Loaded $IMAGE into Kind cluster $KIND_CLUSTER."
elif command -v minikube >/dev/null 2>&1 && minikube status >/dev/null 2>&1; then
  echo "Minikube detected. If pods cannot pull the image, run:"
  echo "  eval \$(minikube docker-env)"
  echo "  docker build -f docker/Dockerfile -t $IMAGE ."
  echo "  eval \$(minikube docker-env -u)"
fi
