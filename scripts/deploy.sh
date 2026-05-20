#!/usr/bin/env bash
set -euo pipefail

kubectl apply -k k8s/app
kubectl apply -k k8s/alerting
kubectl apply -k k8s/monitoring
kubectl apply -k k8s/logging

kubectl rollout status deployment/observability-demo -n demo --timeout=180s
kubectl rollout status deployment/alertmanager -n observability --timeout=180s
kubectl rollout status deployment/prometheus -n observability --timeout=180s
kubectl rollout status deployment/grafana -n observability --timeout=180s
kubectl rollout status statefulset/elasticsearch -n observability --timeout=900s
kubectl rollout status deployment/logstash -n observability --timeout=900s
kubectl rollout status deployment/kibana -n observability --timeout=900s

echo "Deployment completed."
