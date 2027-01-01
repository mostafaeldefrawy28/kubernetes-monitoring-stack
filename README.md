# Kubernetes Monitoring Stack - Prometheus, Grafana & ELK

[![CI](https://github.com/mostafaeldefrawy28/kubernetes-monitoring-stack/actions/workflows/ci.yml/badge.svg)](https://github.com/mostafaeldefrawy28/kubernetes-monitoring-stack/actions/workflows/ci.yml)

Hands-on DevOps portfolio project for building a local Kubernetes observability platform with metrics, dashboards, centralized logs, and alerting.

## Project Overview

This project deploys a containerized Python Flask demo application to Kubernetes and observes it with:

- Prometheus for metrics collection and alert rule evaluation
- Grafana for dashboards and PromQL-based visualization
- Alertmanager for alert routing and lifecycle tracking
- Elasticsearch, Logstash, and Kibana for centralized logging
- Fluent Bit for Kubernetes container log collection
- Docker, Kind or Minikube, Kubernetes YAML, and Linux shell scripts

The lab includes practical incident simulations such as scaling the app to zero, returning failed health checks, generating high CPU/memory usage, and producing HTTP 500 errors.

## Architecture

```mermaid
flowchart LR
    Dev[Developer Workstation] --> Docker[Docker Image Build]
    Docker --> K8s[Kubernetes: Kind or Minikube]

    subgraph K8s[Kubernetes Cluster]
        subgraph Demo[demo namespace]
            App[Flask Demo App Pods]
            Svc[App Service]
            Ing[Ingress demo.local]
            CM[App ConfigMap]
            CM --> App
            Ing --> Svc --> App
        end

        subgraph Obs[observability namespace]
            Prom[Prometheus]
            AM[Alertmanager]
            Webhook[Local Alert Webhook]
            Graf[Grafana]
            NodeExp[Node Exporter]
            KSM[Kube State Metrics]

            FB[Fluent Bit DaemonSet]
            LS[Logstash]
            ES[Elasticsearch]
            KB[Kibana]
        end
    end

    Prom -- scrapes app /metrics --> App
    Prom -- scrapes kubelet/cAdvisor --> K8s
    Prom -- scrapes node metrics --> NodeExp
    Prom -- scrapes object state --> KSM
    Graf -- queries --> Prom
    Prom -- sends firing alerts --> AM
    AM -- routes notifications --> Webhook

    FB -- tails /var/log/containers --> App
    FB -- ships JSON logs --> LS
    LS -- enriches and indexes --> ES
    KB -- searches and visualizes --> ES
```

## Repository Structure

```text
kubernetes-monitoring-stack/
├── app/
├── docker/
├── k8s/
│   ├── app/
│   ├── monitoring/
│   ├── logging/
│   └── alerting/
├── dashboards/
├── docs/
├── scripts/
└── README.md
```

## Tools Used

| Tool | Purpose |
| --- | --- |
| Docker | Builds the demo application image |
| Kubernetes | Runs the application and observability components |
| Kind or Minikube | Local Kubernetes cluster |
| Prometheus | Scrapes metrics and evaluates alert rules |
| Grafana | Visualizes Prometheus metrics |
| Alertmanager | Groups, routes, silences, and resolves alerts |
| Elasticsearch | Stores centralized logs |
| Logstash | Processes and enriches logs before indexing |
| Kibana | Searches and visualizes logs |
| Fluent Bit | Collects Kubernetes container logs from nodes |
| kube-state-metrics | Exposes Kubernetes object state metrics |
| node-exporter | Exposes Linux node metrics |

## Prerequisites

Install one local Kubernetes option:

```bash
# Option A: Kind
kind version
kubectl version --client
docker version

# Option B: Minikube
minikube version
kubectl version --client
docker version
```

Recommended local resources:

```text
CPU:    4 cores minimum
Memory: 8 GB minimum, 12 GB preferred for ELK
Disk:   15 GB free
```

## Setup

### Option A: Kind

```bash
cd kubernetes-monitoring-stack
./scripts/setup-kind.sh
```

This creates a Kind cluster named `observability-lab` and installs the NGINX Ingress Controller.

### Option B: Minikube

```bash
cd kubernetes-monitoring-stack
./scripts/setup-minikube.sh
```

This starts Minikube with 4 CPUs and 8192 MB of memory by default, enables ingress and metrics-server, and waits for both addons. On a lower-memory workstation, choose resources appropriate for your machine and use the core-only deployment below:

```bash
MINIKUBE_CPUS=2 MINIKUBE_MEMORY=4096 ./scripts/setup-minikube.sh
```

`MINIKUBE_DRIVER` defaults to `docker` and can be overridden if needed.

## Build the Demo Application Image

```bash
./scripts/build-image.sh
```

Manual Kind build/load commands:

```bash
docker build -f docker/Dockerfile -t observability-demo:1.0.1 .
kind load docker-image observability-demo:1.0.1 --name observability-lab
```

Manual Minikube build commands:

```bash
eval $(minikube docker-env)
docker build -f docker/Dockerfile -t observability-demo:1.0.1 .
eval $(minikube docker-env -u)
```

## Deploy Everything

```bash
./scripts/deploy.sh
```

The default deploys the full monitoring and ELK logging stack. For a smaller local lab, the core monitoring stack can be deployed and verified independently:

```bash
DEPLOY_LOGGING=false ./scripts/deploy.sh
VERIFY_LOGGING=false ./scripts/verify.sh
```

Run `./scripts/deploy.sh` and `./scripts/verify.sh` again to include ELK when the cluster has sufficient resources.

Manual deployment order:

```bash
kubectl apply -k k8s/app
kubectl apply -k k8s/alerting
kubectl apply -k k8s/monitoring
kubectl apply -k k8s/logging
```

Verify:

```bash
./scripts/verify.sh
kubectl get pods -n demo -o wide
kubectl get pods -n observability -o wide
kubectl get svc -n observability
```

## Access the Tools

Start port-forwarding:

```bash
./scripts/port-forward.sh
```

Open:

| Component | URL | Login |
| --- | --- | --- |
| Demo app | http://localhost:5000 | none |
| Prometheus | http://localhost:9090 | none |
| Grafana | http://localhost:3000 | `admin` / password from the `grafana-admin` Secret (created by `scripts/deploy.sh`; set `GRAFANA_ADMIN_PASSWORD` before first deploy to choose it, or retrieve it with kubectl) |
| Alertmanager | http://localhost:9093 | none |
| Kibana | http://localhost:5601 (when the logging service is deployed) | none |

> Grafana's admin password is stored in the `grafana-admin` Secret created by `scripts/deploy.sh` on first deploy. Set `GRAFANA_ADMIN_PASSWORD` before first deploy to choose it, or retrieve it with `kubectl get secret grafana-admin -n observability -o jsonpath='{.data.password}' | base64 -d`. Keep it private before exposing Grafana beyond your own machine.

If using Ingress:

```bash
echo "127.0.0.1 demo.local" | sudo tee -a /etc/hosts
curl http://demo.local:18080/health  # Kind
curl http://demo.local/health        # Minikube, depending on ingress IP
```

## Demo Application

Endpoints:

```bash
curl http://localhost:5000/
curl http://localhost:5000/health
curl http://localhost:5000/metrics
curl http://localhost:5000/error?status=500&type=manual-test
curl http://localhost:5000/load/cpu?seconds=10
curl http://localhost:5000/load/memory?mb=300&seconds=20
```

Kubernetes resources:

- `Deployment`: runs two Flask replicas
- `Service`: exposes the app internally
- `ConfigMap`: controls app name, version, logging, and health failure mode
- `Ingress`: exposes `demo.local`
- `HPA`: demonstrates autoscaling configuration
- Readiness and liveness probes use `/health`
- Prometheus scraping uses pod and service annotations pointing to `/metrics`

## Prometheus

Prometheus is deployed in `k8s/monitoring`.

It scrapes:

- Kubernetes API server
- Kubernetes nodes
- kubelet cAdvisor container metrics
- Annotated pods
- Annotated services
- node-exporter
- kube-state-metrics
- Demo application `/metrics`

Prometheus discovers targets using `kubernetes_sd_configs`. Kubernetes service discovery returns pods, endpoints, services, and nodes with metadata labels such as namespace, pod name, service name, annotations, and labels. Relabeling keeps only the targets we want, such as pods with `prometheus.io/scrape: "true"`.

Verify targets:

```bash
kubectl port-forward -n observability svc/prometheus 9090:9090
```

Open:

```text
http://localhost:9090/targets
```

Useful PromQL:

```promql
up
up{namespace="demo"}
app_up{job="kubernetes-pods", namespace="demo", app="observability-demo"}
sum(rate(http_requests_total{job="kubernetes-pods", namespace="demo", app="observability-demo"}[5m])) by (endpoint, http_status)
sum(rate(http_requests_total{job="kubernetes-pods", namespace="demo", app="observability-demo", http_status=~"5.."}[5m]))
(sum by (pod) (rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container!="", container!="POD", image!=""}[5m])) or sum by (pod) (rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container=""}[5m])))
(sum by (pod) (container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container!="", container!="POD", image!=""}) or sum by (pod) (container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container=""}))
sum(increase(kube_pod_container_status_restarts_total{namespace="demo"}[15m])) by (pod)
kube_deployment_status_replicas_available{namespace="demo", deployment="observability-demo"}
```

## Grafana

Grafana is provisioned automatically with:

- Prometheus data source
- Dashboard provider
- Kubernetes Observability Stack dashboard

Dashboard file:

```text
dashboards/kubernetes-observability-dashboard.json
```

Dashboard panels:

| Panel | Query | Meaning |
| --- | --- | --- |
| Cluster CPU Usage by Namespace | `sum by (namespace) (sum by (namespace, pod) (rate(container_cpu_usage_seconds_total{namespace!="", pod!="", container!="", container!="POD", image!=""}[5m])) or sum by (namespace, pod) (rate(container_cpu_usage_seconds_total{namespace!="", pod!="", container=""}[5m])))` | Shows CPU cores consumed per namespace |
| Cluster Memory Usage by Namespace | `sum by (namespace) (sum by (namespace, pod) (container_memory_working_set_bytes{namespace!="", pod!="", container!="", container!="POD", image!=""}) or sum by (namespace, pod) (container_memory_working_set_bytes{namespace!="", pod!="", container=""}))` | Shows active memory usage |
| Pod Restarts | `sum(increase(kube_pod_container_status_restarts_total{namespace="demo"}[15m])) by (pod)` | Detects crashing or unstable pods |
| Application Request Rate | `sum(rate(http_requests_total{job="kubernetes-pods", namespace="demo", app="observability-demo"}[5m])) by (endpoint, http_status)` | Shows traffic and status-code split |
| Application Error Rate | 5xx request ratio query | Shows whether users are seeing failures |
| Service Availability | `min(app_up{job="kubernetes-pods", namespace="demo", app="observability-demo"})` | Shows whether health checks report healthy |

## Alertmanager

Alertmanager receives alerts from Prometheus and routes them to a local webhook receiver.

Alert rules:

| Alert | Condition |
| --- | --- |
| `DemoApplicationPodDown` | Deployment has no available replicas |
| `DemoApplicationUnavailable` | Prometheus cannot scrape healthy app targets |
| `DemoApplicationHighErrorRate` | HTTP 5xx ratio is above 5 percent |
| `DemoApplicationHighCpuUsage` | App pod CPU usage is high |
| `DemoApplicationHighMemoryUsage` | App pod memory working set is high |
| `DemoApplicationPodRestarting` | App container restarted recently |

Alert lifecycle:

- `inactive`: expression is false
- `pending`: expression is true but has not passed the `for` duration
- `firing`: expression stayed true long enough and Alertmanager receives it
- `resolved`: expression becomes false and Alertmanager sends a resolved notification

Verify alerts:

```bash
kubectl port-forward -n observability svc/prometheus 9090:9090
kubectl port-forward -n observability svc/alertmanager 9093:9093
```

Open:

```text
http://localhost:9090/alerts
http://localhost:9093
```

Check webhook notifications:

```bash
kubectl logs -n observability deploy/alert-webhook -f
```

## ELK Logging

The logging stack is defined in `k8s/logging` and deployed by default. Skip it explicitly for a core-only local environment using `DEPLOY_LOGGING=false`.

Flow:

```text
/var/log/containers/*.log
  -> Fluent Bit DaemonSet
  -> Logstash HTTP input
  -> Logstash enrichment and tags
  -> Elasticsearch index kubernetes-logs-YYYY.MM.dd
  -> Kibana data view
```

Create a Kibana data view:

1. Open `http://localhost:5601`
2. Go to Stack Management
3. Data Views
4. Create data view
5. Name: `kubernetes-logs-*`
6. Time field: `@timestamp`

Useful Kibana KQL queries:

```text
kubernetes.namespace_name: "demo"
kubernetes.pod_name: observability-demo*
kubernetes.container_name: "app"
log: "ERROR"
tags: "application_error"
tags: "http_5xx"
log: "simulated application error"
log: "health check failed"
stream: "stderr"
```

Logs help during incidents because they show context that metrics do not: request path, error type, status code, restart messages, stack traces, and timestamps that can be correlated with Prometheus alerts and Grafana graphs.

### Verified log ingestion on Minikube — December 26, 2026

The full logging path ran on the existing single-node Docker-backed Minikube v1.38.1 profile with Kubernetes v1.35.1 and a 6 GiB container memory limit. Elasticsearch, Logstash and Kibana used 8.15.2 and Fluent Bit used 3.1.9. The first deployment on December 23 reached the Kibana progress deadline. After restarting the same profile, all four logging workloads were ready and `VERIFY_LOGGING=true bash scripts/verify.sh` completed. Kibana returned HTTP 200 and the single-node Elasticsearch cluster was yellow.

A deliberate HTTP 500 from the demo generated a unique marker. Fluent Bit forwarded the line to Logstash, which added `application_error` and `http_5xx` tags and the `demo` namespace. Elasticsearch returned one matching document in `kubernetes-logs-2026.12.26` and Kibana Discover showed the same message. The [query and observed result](docs/screenshots/elk-ingestion.json) include aggregate Logstash pipeline counters before and after the request. The counts include background traffic.

[Elasticsearch search result](docs/screenshots/elasticsearch-demo-log.png) · [Kibana Discover](docs/screenshots/kibana-demo-logs.png)

To reproduce, use the isolated Minikube context and load the demo image as described above. Allow the JVM services to warm up before verifying. The local manifests disable Elastic security and use ephemeral Elasticsearch storage. Keep the port forwards on loopback.

```bash
DEPLOY_LOGGING=true ELASTIC_TIMEOUT=1200s KIBANA_TIMEOUT=1200s bash scripts/deploy.sh
kubectl wait -n observability --for=condition=Ready pod -l app=kibana --timeout=450s
VERIFY_LOGGING=true bash scripts/verify.sh
```

With the same kubeconfig in separate terminals, run each port forward separately.

```bash
kubectl port-forward -n demo svc/observability-demo 15000:80
kubectl port-forward -n observability pod/elasticsearch-0 19200:9200
kubectl port-forward -n observability deploy/logstash 19600:9600
kubectl port-forward -n observability deploy/kibana 15601:5601
```

```bash
marker="round7-elk-evidence-$(date -u +%Y%m%d%H%M%S)"
curl -sS -w '\nHTTP %{http_code}\n' "http://127.0.0.1:15000/error?status=500&type=$marker"
curl -fsS 'http://127.0.0.1:19600/_node/stats/pipelines?filter_path=pipelines.main.events'
curl -fsSG 'http://127.0.0.1:19200/kubernetes-logs-*/_search' \
  --data-urlencode "q=log:\"$marker\"" --data-urlencode 'pretty=true'
```

After the next flush and index refresh, open `http://127.0.0.1:15601/app/discover` with the `kubernetes-logs-*` data view. Select the last 30 minutes and search for `log : "YOUR_MARKER"`, substituting the marker just generated.

## Incident Simulation

Run port-forwarding first:

```bash
./scripts/port-forward.sh
```

Generate normal traffic:

```bash
REQUESTS=200 ./scripts/generate-traffic.sh
```

### Incident 1: Application Down

```bash
./scripts/simulate-incident.sh down
kubectl get pods -n demo
```

Observe:

- Prometheus target disappears or reports unavailable
- `DemoApplicationPodDown` goes pending, then firing
- Grafana service availability drops
- Alertmanager receives a critical alert

Recover:

```bash
./scripts/simulate-incident.sh recover
```

### Incident 2: Broken Health Check

```bash
./scripts/simulate-incident.sh bad-health
kubectl describe pods -n demo
```

Observe:

- Readiness/liveness probes fail
- Pods may restart
- Prometheus `app_up` becomes `0`
- Kibana shows `health check failed`

Recover:

```bash
./scripts/simulate-incident.sh recover
```

### Incident 3: High CPU

```bash
./scripts/simulate-incident.sh cpu
```

Observe:

- Grafana CPU panel rises for the demo namespace
- Prometheus CPU query rises
- CPU alert may fire if load stays above threshold long enough

### Incident 4: High Memory

```bash
./scripts/simulate-incident.sh memory
```

Observe:

- Grafana memory panel rises
- Prometheus memory query crosses the threshold
- Pod may be killed if it exceeds memory limit

### Incident 5: Error Logs and HTTP 500s

```bash
./scripts/simulate-incident.sh errors
```

Observe:

- Grafana application error rate increases
- `DemoApplicationHighErrorRate` can fire after the `for` duration
- Kibana shows application error logs and `application_error` tags

#### Verify the alert lifecycle

On the isolated lab cluster, wait for the error-rate alert to clear and stop other traffic generators. Keep the demo port forward running. Use this command **instead of** the manual error simulation to run the drill and verify delivery.

```bash
kubectl port-forward -n demo svc/observability-demo 15000:80
```

In a second terminal with the same Kubernetes context:

```bash
BASE_URL=http://127.0.0.1:15000 python3 scripts/verify-alert.py
```

The script checks the Prometheus and Alertmanager APIs through the Kubernetes service proxy in `observability` and reads the local webhook logs. It waits for the first HTTP 500 counter sample before sending 80 requests. It requires Prometheus `pending` and `firing`, Alertmanager `active`, and both webhook notifications with the same fingerprint and start time. It exits with an error if a check fails or the alert has not cleared within nine minutes of the burst.

The rule uses a five-minute rate window and requires more than 5% errors for two minutes. Let the window expire without restarting the app. ELK is optional for this drill.

Each Gunicorn worker handles a share of the requests. Version 1.0.1 combines their counters and histograms in `/metrics` and reports the minimum health value across live workers. This prevents a scrape switching workers from looking like a counter reset. Rebuild and load the new image before redeploying.

On December 31, 2026 (Cairo time), the core stack ran on Minikube v1.38.1 with Kubernetes v1.35.1. The verifier confirmed all 80 HTTP 500 responses. It observed Prometheus `pending` at 29 seconds, `firing` and Alertmanager `active` at 150 seconds, and webhook delivery at 166 seconds. The matching `resolved` notification arrived at 344 seconds. Both webhook POSTs returned HTTP 200. The alert cleared from both APIs and the two demo pods remained healthy without restarts. These elapsed times describe one lab run.

## Troubleshooting

Check pods:

```bash
kubectl get pods -A
kubectl describe pod -n observability <pod-name>
kubectl logs -n observability <pod-name>
```

Image pull problems:

```bash
docker images | grep observability-demo
kind load docker-image observability-demo:1.0.1 --name observability-lab
kubectl rollout restart deployment/observability-demo -n demo
```

Prometheus target missing:

```bash
kubectl get pod -n demo --show-labels
kubectl get pod -n demo -o yaml | grep prometheus.io -n
kubectl logs -n observability deploy/prometheus
```

Grafana dashboard missing:

```bash
kubectl get configmap -n observability | grep grafana
kubectl logs -n observability deploy/grafana
```

Alert not firing:

```bash
kubectl port-forward -n observability svc/prometheus 9090:9090
# Open http://localhost:9090/alerts
kubectl logs -n observability deploy/alertmanager
```

Elasticsearch not starting:

```bash
kubectl describe pod -n observability -l app=elasticsearch
kubectl logs -n observability statefulset/elasticsearch
kubectl top nodes
```

If memory is too low, stop other workloads or start Minikube with more memory:

```bash
minikube delete
minikube start --cpus=4 --memory=12288 --driver=docker
```

Kibana has no logs:

```bash
kubectl logs -n observability ds/fluent-bit
kubectl logs -n observability deploy/logstash
kubectl exec -n observability statefulset/elasticsearch -- curl -s localhost:9200/_cat/indices
```

## Local runtime evidence

On December 23, 2026, the core stack ran in a dedicated Minikube v1.38.1 profile using the Docker driver, Kubernetes v1.35.1, four CPUs and 4096 MiB of memory. ELK logging was explicitly skipped to fit the local resource budget.

- Both application replicas and all core monitoring and alerting workloads completed their rollouts. The application health and Prometheus readiness endpoints returned HTTP 200.
- The documented verification script completed and the metrics-server API became available after its initial warm-up. `kubectl top pods -n demo` returned CPU and memory observations for both application pods.
- Prometheus reported 11 active scrape targets up, including four demo targets across the pod and service discovery jobs. The traffic script ran twice with 60 request batches each, including intermittent intentional HTTP 500 responses.
- Live Prometheus queries returned data for all six Grafana panels after updating the CPU and memory queries to handle pod-level cAdvisor metrics on Minikube. Metric queries prefer labeled container series per pod and fall back to pod-level series to avoid double-counting. App request and error calculations use the pod scrape job so service discovery does not count the same endpoint twice.
- `promtool check rules` found all six alert rules valid. Alert delivery and the ELK path remain separate runtime checks.

**Grafana, populated CPU, memory, application traffic, error and availability panels**

![Live Grafana Kubernetes Observability Stack](docs/screenshots/grafana-dashboard.png)

**Prometheus, all 11 scrape targets up**

![Live Prometheus target status](docs/screenshots/prometheus-targets.png)

### Reproduce the core-stack run

Use an isolated kubeconfig and profile. From the repository root:

```bash
export KUBECONFIG="$(mktemp -d)/kubeconfig"
minikube start -p codex-round6-evidence --driver=docker --cpus=4 --memory=4096 --kubernetes-version=v1.35.1
minikube -p codex-round6-evidence addons enable ingress
minikube -p codex-round6-evidence addons enable metrics-server
kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s
kubectl rollout status deployment/metrics-server -n kube-system --timeout=180s

bash scripts/build-image.sh
minikube -p codex-round6-evidence image load observability-demo:1.0.1
DEPLOY_LOGGING=false APP_TIMEOUT=600s CORE_TIMEOUT=600s bash scripts/deploy.sh
VERIFY_LOGGING=false bash scripts/verify.sh
kubectl top pods -n demo
```

Allow metrics-server and Prometheus several scrape intervals to warm up if needed. Use the same isolated `KUBECONFIG` in each terminal. Start the three port-forwards below in separate terminals, then run `BASE_URL=http://127.0.0.1:15000 REQUESTS=60 bash scripts/generate-traffic.sh` in a separate shell. Open the Prometheus targets page and the provisioned **Kubernetes Observability Stack** Grafana dashboard using the local port-forwards and the existing Grafana Secret procedure above. Use a recent time range and allow the charts to populate.

```bash
kubectl port-forward -n observability svc/prometheus 19090:9090
kubectl port-forward -n observability svc/grafana 13000:3000
kubectl port-forward -n demo svc/observability-demo 15000:80
```

## Validation / CI

GitHub Actions (`.github/workflows/ci.yml`) runs on pushes to `main` and pull requests. It compiles the Flask app and alert verifier, checks the dashboard JSON, validates shell scripts and Kubernetes YAML, renders all Kustomize overlays and builds the demo image. To run the static checks locally, install ShellCheck and kubectl, then run:

```bash
python3 -m py_compile app/app.py app/gunicorn.conf.py scripts/verify-alert.py
python3 -m json.tool dashboards/kubernetes-observability-dashboard.json >/dev/null
for script in scripts/*.sh; do bash -n "$script" || exit $?; done
shellcheck scripts/*.sh
python3 -m pip install -r requirements-ci.txt
python3 - <<'PY'
import glob, yaml
for path in sorted(glob.glob("k8s/**/*.yaml", recursive=True)):
    with open(path) as stream:
        list(yaml.safe_load_all(stream))
PY
for d in app alerting monitoring logging; do kubectl kustomize "k8s/$d" >/dev/null; done
docker build -f docker/Dockerfile -t observability-demo:ci .
bash scripts/check-worker-metrics.sh observability-demo:ci
```

See [RUN_TEST.md](RUN_TEST.md) for the full run/test guide.

## Cleanup

Delete resources:

```bash
./scripts/cleanup.sh
```

Delete local cluster:

```bash
kind delete cluster --name observability-lab
minikube delete
```

## What I Learned

- How Kubernetes services, pods, labels, annotations, and endpoints support metrics discovery
- How Prometheus uses scrape jobs, relabeling, and alert rules
- How Grafana dashboards translate PromQL into operational visibility
- How Alertmanager groups, routes, and resolves alerts
- How Fluent Bit collects container logs from nodes
- How Logstash enriches logs and sends them to Elasticsearch
- How Kibana helps correlate logs with metric-based incidents
- How to simulate and troubleshoot real operational failure modes

## CV and interview preparation

See [CV and interview notes](docs/interview-notes.md) for the draft CV bullets and interview questions.
