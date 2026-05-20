#!/usr/bin/env bash
set -euo pipefail

if ! command -v kind >/dev/null 2>&1 && [[ -x /tmp/kind ]]; then
  PATH="/tmp:$PATH"
fi

if [[ -z "${DOCKER_CONFIG:-}" && -f "${HOME}/.docker/config.json" ]] && grep -q '"credsStore"[[:space:]]*:[[:space:]]*"desktop.exe"' "${HOME}/.docker/config.json"; then
  TEMP_DOCKER_CONFIG="$(mktemp -d)"
  trap 'rm -rf "$TEMP_DOCKER_CONFIG"' EXIT
  printf '{}\n' > "${TEMP_DOCKER_CONFIG}/config.json"
  export DOCKER_CONFIG="$TEMP_DOCKER_CONFIG"
  echo "Using temporary Docker config without the Docker Desktop credential helper."
fi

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
