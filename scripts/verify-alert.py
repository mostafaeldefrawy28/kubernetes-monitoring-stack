"""Exercise the demo error-rate alert through delivery and recovery."""

import json
import subprocess
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote

ALERT = "DemoApplicationHighErrorRate"
PROXY = "/api/v1/namespaces/observability/services"
PROMETHEUS = f"{PROXY}/prometheus:9090/proxy/api/v1"
ALERTMANAGER = f"{PROXY}/alertmanager:9093/proxy/api/v2"
REQUIRED_EVENTS = {
    "Prometheus pending",
    "Prometheus firing",
    "Alertmanager active",
    "Webhook firing",
    "Webhook resolved",
}


def kubectl(*args):
    return subprocess.check_output(["kubectl", "--request-timeout=10s", *args], text=True)


def prometheus(path):
    response = json.loads(kubectl("get", "--raw", f"{PROMETHEUS}/{path}"))
    if response["status"] != "success":
        raise SystemExit("Prometheus query failed")
    return response["data"]


def target(alerts):
    return next((a for a in alerts if a["labels"]["alertname"] == ALERT), None)


def webhook_events(logs, incident):
    # The echo receiver logs each POST as a multi-line JSON object.
    message = []
    for line in logs.splitlines():
        if line == "{":
            message = [line]
            continue
        if not message:
            continue
        message.append(line)
        if line != "}":
            continue
        request = json.loads("\n".join(message))
        message = []
        if request.get("method") != "POST" or request.get("path") != "/alerts":
            continue
        payload = request.get("json") or {}
        if payload.get("receiver") != "local-webhook":
            continue
        for alert in payload.get("alerts", []):
            if (
                alert["labels"]["alertname"] == ALERT
                and alert["fingerprint"] == incident["fingerprint"]
                and alert["startsAt"] == incident["startsAt"]
            ):
                yield alert["status"]


def run():
    def current_alerts():
        prom = target(prometheus("alerts")["alerts"])
        manager = target(json.loads(kubectl("get", "--raw", f"{ALERTMANAGER}/alerts")))
        return prom, manager

    if any(current_alerts()):
        raise SystemExit(f"Wait for {ALERT} to clear before starting a new drill.")

    # Wait for the initial counter sample before generating the burst.
    metric = (
        'http_requests_total{job="kubernetes-pods",namespace="demo",'
        'app="observability-demo",http_status="500"}'
    )
    query = "query?query=" + quote(metric)
    deadline = time.monotonic() + 45
    while not prometheus(query)["result"]:
        if time.monotonic() >= deadline:
            raise SystemExit("Prometheus did not scrape the HTTP 500 counter.")
        time.sleep(2)

    since = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    started = time.monotonic()
    subprocess.run(["bash", Path(__file__).with_name("simulate-incident.sh"), "errors"], check=True)

    seen = set()
    incident = None
    while time.monotonic() - started < 540:
        prom, manager = current_alerts()
        events = []
        if prom:
            events.append(f"Prometheus {prom['state']}")
        if manager and manager["status"]["state"] == "active" and incident is None:
            incident = manager
            events.append("Alertmanager active")
        if incident:
            logs = kubectl("logs", "-n", "observability", "deploy/alert-webhook", f"--since-time={since}")
            events.extend(f"Webhook {status}" for status in webhook_events(logs, incident))
        for event in events:
            if event not in seen:
                print(f"+{time.monotonic() - started:.0f}s {event}", flush=True)
                seen.add(event)
        if REQUIRED_EVENTS <= seen and not prom and not manager:
            print(f"{ALERT} lifecycle verified.")
            return
        time.sleep(3)
    raise SystemExit(f"Timed out waiting for {ALERT} to clear. Missing: {sorted(REQUIRED_EVENTS - seen)}")


if __name__ == "__main__":
    try:
        run()
    except subprocess.CalledProcessError as error:
        raise SystemExit(f"{error.cmd[0]} failed with exit code {error.returncode}") from None
