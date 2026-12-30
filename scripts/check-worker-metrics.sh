#!/usr/bin/env bash
set -euo pipefail

image="${1:-observability-demo:1.0.1}"
container=$(docker run --rm -d -p 127.0.0.1::5000 "$image")
trap 'docker stop "$container" >/dev/null' EXIT
BASE_URL="http://$(docker port "$container" 5000)"
export BASE_URL

curl --silent --show-error --fail --retry 10 --retry-delay 1 --retry-all-errors \
  --max-time 5 "$BASE_URL/health" >/dev/null
bash "$(dirname "$0")/simulate-incident.sh" errors

for ((i = 0; i < 25; i++)); do
  metrics=$(curl --silent --show-error --fail --max-time 5 "$BASE_URL/metrics")
  if ! grep -Fxq 'http_requests_total{endpoint="/error",http_status="500",method="GET"} 80.0' <<<"$metrics"; then
    echo "Scrape $((i + 1)) did not report all 80 errors across Gunicorn workers." >&2
    exit 1
  fi
done
echo "All 25 scrapes reported 80 HTTP 500 responses."
