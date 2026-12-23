#!/usr/bin/env bash
set -euo pipefail

APP_TIMEOUT="${APP_TIMEOUT:-300s}"
CORE_TIMEOUT="${CORE_TIMEOUT:-300s}"
ELASTIC_TIMEOUT="${ELASTIC_TIMEOUT:-1200s}"
KIBANA_TIMEOUT="${KIBANA_TIMEOUT:-1200s}"
DEPLOY_LOGGING="${DEPLOY_LOGGING:-true}"
if [[ "$DEPLOY_LOGGING" != true && "$DEPLOY_LOGGING" != false ]]; then
  echo "DEPLOY_LOGGING must be true or false." >&2
  exit 1
fi

rollout() {
  local target="$1"
  local namespace="$2"
  local timeout="$3"

  echo "Waiting for ${target} in namespace ${namespace} (timeout ${timeout})..."
  kubectl rollout status "$target" -n "$namespace" --timeout="$timeout"
}

kubectl apply -k k8s/app
kubectl apply -k k8s/alerting
kubectl apply -f k8s/monitoring/00-namespace.yaml
if ! kubectl get secret grafana-admin -n observability >/dev/null 2>&1; then
  kubectl create secret generic grafana-admin -n observability \
    --from-literal=password="${GRAFANA_ADMIN_PASSWORD:-$(openssl rand -base64 18)}"
  echo "Created grafana-admin Secret. Retrieve the password with:"
  echo "kubectl get secret grafana-admin -n observability -o jsonpath='{.data.password}' | base64 -d; echo"
fi
kubectl apply -k k8s/monitoring

rollout deployment/observability-demo demo "$APP_TIMEOUT"
rollout deployment/alert-webhook observability "$CORE_TIMEOUT"
rollout deployment/alertmanager observability "$CORE_TIMEOUT"
rollout deployment/prometheus observability "$CORE_TIMEOUT"
rollout deployment/grafana observability "$CORE_TIMEOUT"
rollout deployment/kube-state-metrics observability "$CORE_TIMEOUT"
rollout daemonset/node-exporter observability "$CORE_TIMEOUT"

if [[ "$DEPLOY_LOGGING" == false ]]; then
  echo "Core monitoring stack deployed. ELK logging was skipped at your request."
  exit 0
fi

kubectl apply -f k8s/logging/00-namespace.yaml
kubectl apply -f k8s/logging/01-elasticsearch.yaml
rollout statefulset/elasticsearch observability "$ELASTIC_TIMEOUT"

kubectl apply -f k8s/logging/02-logstash.yaml
kubectl apply -f k8s/logging/03-kibana.yaml
kubectl apply -f k8s/logging/04-fluent-bit.yaml

rollout deployment/logstash observability "$ELASTIC_TIMEOUT"
rollout deployment/kibana observability "$KIBANA_TIMEOUT"
rollout daemonset/fluent-bit observability "$CORE_TIMEOUT"

echo "Deployment completed."
