#!/usr/bin/env bash
set -euo pipefail

SCENARIO="${1:-help}"
BASE_URL="${BASE_URL:-http://localhost:5000}"

case "$SCENARIO" in
  down)
    kubectl scale deployment/observability-demo -n demo --replicas=0
    echo "Scaled application to zero replicas. Watch Prometheus, Alertmanager, and Grafana."
    ;;
  recover)
    kubectl scale deployment/observability-demo -n demo --replicas=2
    kubectl patch configmap observability-demo-config -n demo --type merge -p '{"data":{"FAIL_HEALTH":"false"}}'
    kubectl rollout restart deployment/observability-demo -n demo
    echo "Restored application replicas and health configuration."
    ;;
  bad-health)
    kubectl patch configmap observability-demo-config -n demo --type merge -p '{"data":{"FAIL_HEALTH":"true"}}'
    kubectl rollout restart deployment/observability-demo -n demo
    echo "Forced health endpoint failures through ConfigMap."
    ;;
  cpu)
    for i in $(seq 1 20); do
      curl -s "$BASE_URL/load/cpu?seconds=10" >/dev/null &
    done
    wait
    echo "Generated CPU load."
    ;;
  memory)
    curl -s "$BASE_URL/load/memory?mb=450&seconds=30" >/dev/null || true
    echo "Generated memory pressure."
    ;;
  errors)
    for ((i = 0; i < 80; i++)); do
      status=$(curl --silent --show-error --max-time 5 --output /dev/null --write-out '%{http_code}' \
        "$BASE_URL/error?status=500&type=incident-simulation")
      if [[ "$status" != 500 ]]; then
        echo "Request $((i + 1)) expected HTTP 500, received HTTP $status." >&2
        exit 1
      fi
      sleep 0.1
    done
    echo "Confirmed 80 HTTP 500 responses."
    ;;
  *)
    cat <<USAGE
Usage: $0 <scenario>

Scenarios:
  down        Scale the app to zero replicas.
  bad-health  Make /health return 503 by patching ConfigMap and restarting pods.
  cpu         Generate CPU load through /load/cpu.
  memory      Generate memory pressure through /load/memory.
  errors      Generate HTTP 500 responses and error logs.
  recover     Restore replicas and healthy config.

Run scripts/port-forward.sh in another terminal before cpu, memory, or errors.
USAGE
    ;;
esac
