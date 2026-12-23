#!/usr/bin/env bash
set -euo pipefail

WAIT_TIMEOUT="${WAIT_TIMEOUT:-300s}"
VERIFY_LOGGING="${VERIFY_LOGGING:-true}"
if [[ "$VERIFY_LOGGING" != true && "$VERIFY_LOGGING" != false ]]; then
  echo "VERIFY_LOGGING must be true or false." >&2
  exit 1
fi

rollout() {
  local target="$1"
  local namespace="$2"

  kubectl rollout status "$target" -n "$namespace" --timeout="$WAIT_TIMEOUT"
}

echo "Checking rollout health..."
rollout deployment/observability-demo demo
rollout deployment/alert-webhook observability
rollout deployment/alertmanager observability
rollout deployment/prometheus observability
rollout deployment/grafana observability
rollout deployment/kube-state-metrics observability
rollout daemonset/node-exporter observability
if [[ "$VERIFY_LOGGING" == true ]]; then
  rollout statefulset/elasticsearch observability
  rollout deployment/logstash observability
  rollout deployment/kibana observability
  rollout daemonset/fluent-bit observability
else
  echo "Skipping ELK rollout checks at your request."
fi

echo
echo "Checking in-cluster endpoints..."
kubectl exec -n demo deploy/observability-demo -- python -c "from urllib.request import urlopen; r=urlopen('http://127.0.0.1:5000/health', timeout=5); print('demo /health:', r.status); raise SystemExit(0 if r.status == 200 else 1)"
kubectl exec -n observability deploy/prometheus -- wget -qO- "http://127.0.0.1:9090/-/ready" >/dev/null
echo "prometheus /-/ready: 200"
if [[ "$VERIFY_LOGGING" == true ]]; then
  kubectl exec -n observability statefulset/elasticsearch -- curl -fsS "http://127.0.0.1:9200/_cluster/health?wait_for_status=yellow&timeout=10s" >/dev/null
  echo "elasticsearch cluster health: yellow or green"
  kubectl exec -n observability deploy/kibana -- curl -fsS "http://127.0.0.1:5601/api/status" >/dev/null
  echo "kibana /api/status: 200"
fi
kubectl get --raw /apis/metrics.k8s.io/v1beta1/namespaces/demo/pods >/dev/null
echo "metrics-server API: available"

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
echo "Verification completed."
