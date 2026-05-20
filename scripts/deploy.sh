#!/usr/bin/env bash
set -euo pipefail

APP_TIMEOUT="${APP_TIMEOUT:-300s}"
CORE_TIMEOUT="${CORE_TIMEOUT:-300s}"
ELASTIC_TIMEOUT="${ELASTIC_TIMEOUT:-1200s}"
KIBANA_TIMEOUT="${KIBANA_TIMEOUT:-1200s}"

rollout() {
  local target="$1"
  local namespace="$2"
  local timeout="$3"

  echo "Waiting for ${target} in namespace ${namespace} (timeout ${timeout})..."
  kubectl rollout status "$target" -n "$namespace" --timeout="$timeout"
}

kubectl apply -k k8s/app
kubectl apply -k k8s/alerting
kubectl apply -k k8s/monitoring

rollout deployment/observability-demo demo "$APP_TIMEOUT"
rollout deployment/alert-webhook observability "$CORE_TIMEOUT"
rollout deployment/alertmanager observability "$CORE_TIMEOUT"
rollout deployment/prometheus observability "$CORE_TIMEOUT"
rollout deployment/grafana observability "$CORE_TIMEOUT"
rollout deployment/kube-state-metrics observability "$CORE_TIMEOUT"
rollout daemonset/node-exporter observability "$CORE_TIMEOUT"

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
