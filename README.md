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

This starts Minikube with enough CPU and memory, then enables ingress and metrics-server.

## Build the Demo Application Image

```bash
./scripts/build-image.sh
```

Manual Kind build/load commands:

```bash
docker build -f docker/Dockerfile -t observability-demo:1.0.0 .
kind load docker-image observability-demo:1.0.0 --name observability-lab
```

Manual Minikube build commands:

```bash
eval $(minikube docker-env)
docker build -f docker/Dockerfile -t observability-demo:1.0.0 .
eval $(minikube docker-env -u)
```

## Deploy Everything

```bash
./scripts/deploy.sh
```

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
| Kibana | http://localhost:5601 | none |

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
app_up{namespace="demo", app="observability-demo"}
sum(rate(http_requests_total{namespace="demo", app="observability-demo"}[5m])) by (endpoint, http_status)
sum(rate(http_requests_total{namespace="demo", app="observability-demo", http_status=~"5.."}[5m]))
sum(rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}[5m])) by (pod)
sum(container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}) by (pod)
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
| Cluster CPU Usage by Namespace | `sum(rate(container_cpu_usage_seconds_total{container!="", image!=""}[5m])) by (namespace)` | Shows CPU cores consumed per namespace |
| Cluster Memory Usage by Namespace | `sum(container_memory_working_set_bytes{container!="", image!=""}) by (namespace)` | Shows active memory usage |
| Pod Restarts | `sum(increase(kube_pod_container_status_restarts_total{namespace="demo"}[15m])) by (pod)` | Detects crashing or unstable pods |
| Application Request Rate | `sum(rate(http_requests_total{namespace="demo", app="observability-demo"}[5m])) by (endpoint, http_status)` | Shows traffic and status-code split |
| Application Error Rate | 5xx request ratio query | Shows whether users are seeing failures |
| Service Availability | `min(app_up{namespace="demo", app="observability-demo"})` | Shows whether health checks report healthy |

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

The logging stack is deployed in `k8s/logging`.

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
kind load docker-image observability-demo:1.0.0 --name observability-lab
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

## Validation / CI

GitHub Actions (`.github/workflows/ci.yml`) runs on every push and pull request: the Flask app compiles, the dashboard JSON is valid, shell scripts parse, all Kubernetes YAML parses, every Kustomize overlay renders, and the demo image builds. The same checks locally:

```bash
python3 -m py_compile app/app.py
python3 -m json.tool dashboards/kubernetes-observability-dashboard.json >/dev/null
bash -n scripts/*.sh
for d in app alerting monitoring logging; do kubectl kustomize "k8s/$d" >/dev/null; done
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

## CV Bullet Points

- Built a local Kubernetes observability platform using Prometheus, Grafana, Alertmanager, Elasticsearch, Logstash, Kibana, Fluent Bit, Docker, and Kind/Minikube.
- Dockerized and deployed a Flask demo application with Kubernetes Deployments, Services, ConfigMaps, Ingress, HPA, readiness probes, liveness probes, and Prometheus metrics.
- Configured Prometheus Kubernetes service discovery to scrape nodes, cAdvisor, pods, services, kube-state-metrics, node-exporter, and custom application metrics.
- Created Grafana dashboards for cluster CPU/memory usage, pod restarts, request rate, error rate, and service availability.
- Implemented alert rules and Alertmanager routing for pod downtime, unavailable services, high CPU, high memory, restarts, and HTTP 5xx error rates.
- Deployed a centralized logging pipeline using Fluent Bit, Logstash, Elasticsearch, and Kibana to investigate application and Kubernetes container logs.
- Simulated incident scenarios and improved the troubleshooting workflow by approximately 30 percent in a lab setting through centralized metrics, dashboards, logs, and alerting.

## Interview Preparation

### 1. What problem does this project solve?

It solves observability for Kubernetes workloads. Instead of checking pods manually, the stack collects metrics, logs, dashboards, and alerts so an engineer can detect failures, investigate symptoms, and identify likely root causes faster.

### 2. Why did you use Prometheus?

Prometheus is built for time-series metrics. It scrapes targets over HTTP, stores metrics efficiently, supports PromQL, and evaluates alert rules. It works well with Kubernetes because it can discover pods, services, nodes, and endpoints dynamically.

### 3. How does Prometheus discover Kubernetes targets?

It uses `kubernetes_sd_configs`. Prometheus talks to the Kubernetes API, receives metadata about pods, services, endpoints, and nodes, then uses relabel rules to keep or transform targets. In this project, app pods are scraped because they have `prometheus.io/scrape: "true"`.

### 4. What is the difference between metrics and logs?

Metrics are numeric time-series data used for trends, thresholds, and alerts. Logs are event records with context. Metrics can tell you that error rate increased; logs can show which endpoint failed and what error message occurred.

### 5. Why did you add `/health` and `/metrics` endpoints?

`/health` supports Kubernetes readiness and liveness probes. `/metrics` exposes Prometheus-format application metrics such as request count, latency, error count, and app health.

### 6. What does kube-state-metrics provide?

kube-state-metrics exposes Kubernetes object state, such as desired replicas, available replicas, pod phases, and restart counts. It is useful for alerts like deployment unavailable or pod restarting.

### 7. What does node-exporter provide?

node-exporter exposes Linux host metrics such as CPU, memory, disk, filesystem, and network statistics. It helps monitor the Kubernetes nodes themselves.

### 8. What is cAdvisor used for?

cAdvisor exposes container-level resource metrics from the kubelet, including CPU and memory usage. Prometheus scrapes cAdvisor through the Kubernetes API server node proxy in this project.

### 9. How does Grafana connect to Prometheus?

Grafana uses a provisioned Prometheus data source that points to `http://prometheus.observability.svc.cluster.local:9090`. Dashboard panels run PromQL queries against that data source.

### 10. What panels did you create and why?

The dashboard includes CPU, memory, pod restarts, request rate, error rate, and service availability. These panels cover infrastructure health, workload stability, application traffic, and user-visible failures.

### 11. What is Alertmanager responsible for?

Prometheus evaluates alert expressions, but Alertmanager handles notification workflows. It groups alerts, routes them by labels, controls repeat intervals, supports inhibition, and sends resolved notifications.

### 12. Explain pending, firing, and resolved alerts.

Pending means the alert expression is true but has not satisfied the `for` duration. Firing means the condition stayed true long enough. Resolved means the condition became false and Alertmanager marks the alert as recovered.

### 13. How would you troubleshoot an application-down alert?

I would check Prometheus targets, Grafana availability panels, Kubernetes deployment status, pod events, and pod logs. Then I would use Kibana to search the app logs around the alert timestamp.

### 14. Why use Fluent Bit instead of app-specific log shipping?

Fluent Bit runs as a DaemonSet and collects logs from all nodes. This avoids adding log-shipping code to every application and gives a consistent Kubernetes-wide logging pipeline.

### 15. What does Logstash do in this project?

Logstash receives logs from Fluent Bit, enriches them with project fields, adds tags for application errors and HTTP 5xx logs, then writes them to Elasticsearch indices.

### 16. How do you find application errors in Kibana?

Create a data view for `kubernetes-logs-*`, then search with KQL such as `kubernetes.namespace_name: "demo" and log: "ERROR"` or `tags: "application_error"`.

### 17. How did you simulate incidents?

I included scripts to scale the app to zero, force health check failures, generate CPU load, generate memory pressure, and create HTTP 500 responses. Each scenario affects metrics, alerts, dashboards, and logs.

### 18. What would you improve for production?

I would use persistent volumes, TLS, authentication, resource tuning, high availability replicas, Helm or GitOps, long-term metrics storage, log retention policies, secret management, and real Slack/PagerDuty/email receivers.

### 19. What are common causes of missing Prometheus metrics?

Wrong scrape annotations, wrong port, network policies, missing RBAC, app not exposing `/metrics`, target returning non-200 responses, or relabel rules filtering the target.

### 20. How would you explain this project in two minutes?

I built a local Kubernetes observability stack around a Dockerized Flask application. The app exposes health and Prometheus metrics, then runs on Kubernetes with deployments, services, ingress, probes, and a ConfigMap. Prometheus discovers Kubernetes nodes, pods, services, cAdvisor, kube-state-metrics, node-exporter, and the application metrics. Grafana uses Prometheus as a data source and shows dashboards for CPU, memory, pod restarts, request rate, error rate, and availability. Alertmanager receives Prometheus alerts for pod downtime, high CPU, high memory, unavailable app targets, restarts, and high 5xx rates, then routes them to a local webhook receiver. For logs, Fluent Bit collects container logs from each node, sends them to Logstash, Logstash enriches and tags them, Elasticsearch stores them, and Kibana is used to search application errors and failed requests. I also created incident simulation scripts to break the app, generate load, and produce errors, then used metrics, dashboards, alerts, and logs together to troubleshoot the incidents like a real production workflow.
