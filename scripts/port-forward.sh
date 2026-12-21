#!/usr/bin/env bash
set -euo pipefail

cleanup() {
  jobs -p | xargs -r kill
}
trap cleanup EXIT

kubectl port-forward -n observability svc/prometheus 9090:9090 &
kubectl port-forward -n observability svc/grafana 3000:3000 &
kubectl port-forward -n observability svc/alertmanager 9093:9093 &
kubectl port-forward -n observability svc/kibana 5601:5601 &
kubectl port-forward -n demo svc/observability-demo 5000:80 &

cat <<MSG
Port forwards are running:
  Demo app:     http://localhost:5000
  Prometheus:   http://localhost:9090
  Grafana:      http://localhost:3000  admin / password in the grafana-admin Secret
  Alertmanager: http://localhost:9093
  Kibana:       http://localhost:5601

Press Ctrl+C to stop all port forwards.
MSG

wait
