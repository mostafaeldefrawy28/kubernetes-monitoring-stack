#!/usr/bin/env bash
set -euo pipefail

cleanup() {
  # A port-forward can exit before cleanup runs; ignore that normal race.
  jobs -pr | xargs -r kill 2>/dev/null || true
}
trap cleanup EXIT

kubectl port-forward -n observability svc/prometheus 9090:9090 &
kubectl port-forward -n observability svc/grafana 3000:3000 &
kubectl port-forward -n observability svc/alertmanager 9093:9093 &
kubectl port-forward -n demo svc/observability-demo 5000:80 &

KIBANA_URL="  Kibana:       unavailable (logging service not found)"
if kubectl get svc/kibana -n observability >/dev/null 2>&1; then
  kubectl port-forward -n observability svc/kibana 5601:5601 &
  KIBANA_URL="  Kibana:       http://localhost:5601"
fi

cat <<MSG
Port forwards are running:
  Demo app:     http://localhost:5000
  Prometheus:   http://localhost:9090
  Grafana:      http://localhost:3000  admin / password in the grafana-admin Secret
  Alertmanager: http://localhost:9093
${KIBANA_URL}

Press Ctrl+C to stop all port forwards.
MSG

wait
