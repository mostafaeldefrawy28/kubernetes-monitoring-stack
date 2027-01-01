# How to Run, Test, and Upload This Project to GitHub

This guide explains how to run the full Kubernetes Monitoring Stack locally, test every major component, simulate incidents, and upload the project to GitHub.

## 1. Prerequisites

Install these tools first:

```bash
docker version
kubectl version --client
kind version
git --version
```

Optional Minikube alternative:

```bash
minikube version
```

Recommended machine resources:

```text
CPU: 4 cores minimum
RAM: 8 GB minimum, 12 GB preferred
Disk: 15 GB free
```

## 2. Start a Local Kubernetes Cluster

### Option A: Kind

```bash
cd "Kubernetes Monitoring Stack"
./scripts/setup-kind.sh
```

Verify:

```bash
kubectl cluster-info
kubectl get nodes
kubectl get pods -A
```

### Option B: Minikube

```bash
cd "Kubernetes Monitoring Stack"
./scripts/setup-minikube.sh
```

Verify:

```bash
kubectl cluster-info
kubectl get nodes
kubectl get pods -A
```

## 3. Build the Demo Application Image

```bash
./scripts/build-image.sh
```

Verify the image exists locally:

```bash
docker images | grep observability-demo
```

For Kind, verify the image was loaded into the cluster:

```bash
docker exec -it observability-lab-control-plane crictl images | grep observability-demo
```

## 4. Deploy the Full Project

```bash
./scripts/deploy.sh
```

This deploys:

- Demo Flask application
- Prometheus
- Grafana
- Alertmanager
- Local alert webhook
- Elasticsearch
- Logstash
- Kibana
- Fluent Bit
- kube-state-metrics
- node-exporter

Verify all workloads:

```bash
./scripts/verify.sh
kubectl get pods -n demo -o wide
kubectl get pods -n observability -o wide
kubectl get svc -n observability
```

## 5. Access the Tools

Run port-forwarding:

```bash
./scripts/port-forward.sh
```

Open these URLs:

```text
Demo app:     http://localhost:5000
Prometheus:   http://localhost:9090
Grafana:      http://localhost:3000
Alertmanager: http://localhost:9093
Kibana:       http://localhost:5601
```

Grafana login:

```text
Username: admin
Password: (from the grafana-admin Secret — see README)
```

## 6. Test the Demo Application

In a second terminal:

```bash
curl http://localhost:5000/
curl http://localhost:5000/health
curl http://localhost:5000/metrics
curl http://localhost:5000/error?status=500&type=manual-test
curl http://localhost:5000/load/cpu?seconds=5
curl http://localhost:5000/load/memory?mb=100&seconds=5
```

Generate normal traffic:

```bash
REQUESTS=200 ./scripts/generate-traffic.sh
```

## 7. Test Prometheus

Open:

```text
http://localhost:9090/targets
```

Confirm these targets are `UP`:

- `kubernetes-pods`
- `kubernetes-services`
- `kubernetes-nodes`
- `kubernetes-cadvisor`
- `node-exporter`
- `kube-state-metrics`
- `prometheus`

Run PromQL queries:

```promql
up
up{namespace="demo"}
app_up{namespace="demo", app="observability-demo"}
sum(rate(http_requests_total{namespace="demo", app="observability-demo"}[5m])) by (endpoint, http_status)
sum(rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}[5m])) by (pod)
sum(container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}) by (pod)
```

## 8. Test Grafana

Open:

```text
http://localhost:3000
```

Login with:

```text
admin / password in the grafana-admin Secret
```

Check:

- Prometheus data source is configured
- `Kubernetes Observability Stack` dashboard is available
- CPU and memory panels show data
- Application request rate changes after traffic generation
- Error rate changes after calling `/error`
- Service availability shows the app status

## 9. Test Alertmanager

Open:

```text
http://localhost:9090/alerts
http://localhost:9093
```

Watch webhook logs:

```bash
kubectl logs -n observability deploy/alert-webhook -f
```

Trigger an app-down alert:

```bash
./scripts/simulate-incident.sh down
```

Wait one to two minutes, then check:

```bash
kubectl get deploy -n demo
kubectl get pods -n demo
```

Open:

```text
http://localhost:9090/alerts
http://localhost:9093
```

Recover:

```bash
./scripts/simulate-incident.sh recover
```

## 10. Test ELK and Fluent Bit Logging

Open Kibana:

```text
http://localhost:5601
```

Create a Kibana data view:

```text
Name: kubernetes-logs-*
Time field: @timestamp
```

Generate logs:

```bash
./scripts/simulate-incident.sh errors
kubectl logs -n demo -l app=observability-demo --tail=50
```

Search in Kibana using KQL:

```text
kubernetes.namespace_name: "demo"
kubernetes.pod_name: observability-demo*
log: "ERROR"
log: "simulated application error"
tags: "application_error"
tags: "http_5xx"
```

Verify Elasticsearch indices:

```bash
kubectl port-forward -n observability svc/elasticsearch 9200:9200
curl http://localhost:9200/_cat/indices?v
```

## 11. Incident Simulation Tests

Keep `./scripts/port-forward.sh` running in another terminal.

### Application Down

```bash
./scripts/simulate-incident.sh down
```

Expected result:

- Demo pods scale to zero
- Prometheus alert becomes pending, then firing
- Grafana service availability drops
- Alertmanager receives an alert

Recover:

```bash
./scripts/simulate-incident.sh recover
```

### Broken Health Check

```bash
./scripts/simulate-incident.sh bad-health
```

Expected result:

- `/health` returns unhealthy
- Kubernetes probes fail
- App logs contain health check errors
- Prometheus and Grafana show degraded availability

Recover:

```bash
./scripts/simulate-incident.sh recover
```

### High CPU

```bash
./scripts/simulate-incident.sh cpu
```

Expected result:

- Grafana CPU panel increases
- Prometheus CPU query increases
- CPU alert may fire if the condition lasts long enough

### High Memory

```bash
./scripts/simulate-incident.sh memory
```

Expected result:

- Grafana memory panel increases
- Prometheus memory query increases
- Pod may restart if memory limit is exceeded

### HTTP Errors and Error Logs

```bash
./scripts/simulate-incident.sh errors
```

Expected result:

- Grafana error rate increases
- Prometheus error-rate alert may fire
- Kibana shows error logs

To check delivery and recovery, wait for the error-rate alert to clear and run `python3 scripts/verify-alert.py` with the demo port forward still running. This command generates its own error burst. See the [alert lifecycle drill](README.md#verify-the-alert-lifecycle).

## 12. Local Validation Before Uploading

Run these checks before pushing to GitHub (CI runs the same checks):

```bash
python3 -m py_compile app/app.py app/gunicorn.conf.py scripts/verify-alert.py
python3 -m json.tool dashboards/kubernetes-observability-dashboard.json >/dev/null
for script in scripts/*.sh; do bash -n "$script" || exit $?; done
shellcheck scripts/*.sh
kubectl kustomize k8s/app >/tmp/kms-app.yaml
kubectl kustomize k8s/alerting >/tmp/kms-alerting.yaml
kubectl kustomize k8s/monitoring >/tmp/kms-monitoring.yaml
kubectl kustomize k8s/logging >/tmp/kms-logging.yaml
docker build -f docker/Dockerfile -t observability-demo:ci .
bash scripts/check-worker-metrics.sh observability-demo:ci
```

If a cluster is running, also test Kubernetes client-side dry run:

```bash
kubectl apply --dry-run=client -k k8s/app
kubectl apply --dry-run=client -k k8s/alerting
kubectl apply --dry-run=client -k k8s/monitoring
kubectl apply --dry-run=client -k k8s/logging
```

Check repository contents:

```bash
find . -maxdepth 3 -type f | sort
```

## 13. Cleanup

Delete project resources:

```bash
./scripts/cleanup.sh
```

Delete Kind cluster:

```bash
kind delete cluster --name observability-lab
```

Delete Minikube cluster:

```bash
minikube delete
```

## 14. Upload the Project to GitHub

Create an empty repository named `kubernetes-monitoring-stack` on GitHub (no README, license, or .gitignore initialization, this repo already has them), then:

```bash
git remote add origin https://github.com/mostafaeldefrawy28/kubernetes-monitoring-stack.git
git branch -M main
git push -u origin main
```

Or with the GitHub CLI:

```bash
gh repo create mostafaeldefrawy28/kubernetes-monitoring-stack --public --source=. --remote=origin --push
```

## 15. Recommended Repository Description

```text
Production-like local Kubernetes observability lab using Prometheus, Grafana, Alertmanager, Elasticsearch, Logstash, Kibana, Fluent Bit, Docker, and Kind/Minikube.
```

## 16. Recommended Topics

```text
kubernetes devops observability prometheus grafana alertmanager elk elasticsearch kibana fluent-bit docker kind minikube
```
