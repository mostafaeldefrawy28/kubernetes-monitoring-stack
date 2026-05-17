#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:5000}"
REQUESTS="${REQUESTS:-100}"

for i in $(seq 1 "$REQUESTS"); do
  curl -fsS "$BASE_URL/health" >/dev/null || true
  curl -fsS "$BASE_URL/" >/dev/null || true

  if (( i % 10 == 0 )); then
    curl -s "$BASE_URL/error?status=500&type=traffic-test" >/dev/null || true
  fi

  sleep 0.2
done

echo "Generated $REQUESTS request batches against $BASE_URL."
