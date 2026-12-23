# AGENTS.md

## What this repository is

Kubernetes Monitoring Stack: a Flask demo app (`app/app.py`, port 5000) deployed to a local kind or minikube cluster and observed with Prometheus, Grafana, Alertmanager and an ELK logging path. Everything is plain YAML with Kustomize: `k8s/app`, `k8s/monitoring`, `k8s/alerting`, `k8s/logging`, each with its own `kustomization.yaml`, plus `k8s/kind-config.yaml`. The Grafana dashboard is a single JSON file at `dashboards/kubernetes-observability-dashboard.json`. The shell scripts in `scripts/` are the whole workflow: build the image, deploy, verify, generate traffic, simulate an incident, port-forward, clean up.

CI is GitHub Actions (`.github/workflows/ci.yml`): app compile, dashboard JSON, shell syntax, YAML parse, Kustomize render for all four overlays, and the demo image build. It does not deploy to a cluster; runtime validation is still the scripts.

## Hard rules

- Do not commit a kubeconfig, a Secret with real values, or a token. `scripts/setup-kind.sh` and `setup-minikube.sh` create local clusters; nothing they produce belongs in Git.
- Do not run `scripts/cleanup.sh` or `kubectl delete namespace` against a cluster that has data you did not create. It removes the namespaces this project deploys into.
- `scripts/deploy.sh` is the only supported apply path: it applies `k8s/app`, `k8s/alerting` and `k8s/monitoring` with `kubectl apply -k`, waits on rollout, then applies the `k8s/logging` files one by one by default (Elasticsearch first, waiting for it before Logstash/Kibana/Fluent Bit). `DEPLOY_LOGGING=false` explicitly skips the logging stack for resource-limited local labs; use `VERIFY_LOGGING=false` for the corresponding verification. Do not hand-apply individual files out of order.
- Keep the manifests Kustomize-first. A new loose YAML at the repo root or inside a directory without a `kustomization.yaml` entry is invisible to `deploy.sh` and therefore dead.
- The dashboard JSON stays valid JSON and keeps its panel `expr` values pointing at metrics Prometheus actually scrapes (the app exposes `prometheus.io/scrape` and `prometheus.io/port` annotations on its Service).
- Alert rules in `k8s/alerting/01-prometheus-alert-rules.yaml` must reference real metrics and a real `alertmanager` endpoint.

## Commands

- Cluster: `./scripts/setup-kind.sh` or `./scripts/setup-minikube.sh`
- Image: `./scripts/build-image.sh`
- Deploy: `./scripts/deploy.sh`
- Health: `./scripts/verify.sh` (rollout status across `demo` and `observability`)
- Load and failure drills: `./scripts/generate-traffic.sh`, `./scripts/simulate-incident.sh`
- Access: `./scripts/port-forward.sh`
- Teardown: `./scripts/cleanup.sh`
- Render without a cluster: `kubectl kustomize k8s/app`, and the same for `k8s/monitoring`, `k8s/alerting`, `k8s/logging`
- Dashboard JSON: `python3 -m json.tool dashboards/kubernetes-observability-dashboard.json >/dev/null`

## Code Review Rules

- Any manifest change must still render: `kubectl kustomize` on the affected directory.
- A new resource joins the matching `kustomization.yaml`, or it is dead weight.
- Prometheus/Grafana/Alertmanager changes must keep the ServiceMonitor-style scrape annotations and the Alertmanager target consistent with `scripts/deploy.sh`.
- Dashboard changes must keep the JSON valid and the panel queries tied to metrics the stack exports.
- Scripts stay `set -euo pipefail` and must not hardcode a namespace or context that the README does not document.
- No secret, kubeconfig or token enters the repo; local cluster artifacts stay out.

## Before opening a pull request

Run `$pre-merge-manifest-review`.
