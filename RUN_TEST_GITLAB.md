# How to Run, Test, and Upload This Project to GitLab

This guide explains how to run the full Kubernetes Monitoring Stack locally, test every major component, simulate incidents, and upload the project to GitLab.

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
Password: admin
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
admin / admin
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

## 12. Local Validation Before Uploading

Run these checks before pushing to GitLab:

```bash
python3 -m py_compile app/app.py
python3 -m json.tool dashboards/kubernetes-observability-dashboard.json >/dev/null
bash -n scripts/*.sh
kubectl kustomize k8s/app >/tmp/kms-app.yaml
kubectl kustomize k8s/alerting >/tmp/kms-alerting.yaml
kubectl kustomize k8s/monitoring >/tmp/kms-monitoring.yaml
kubectl kustomize k8s/logging >/tmp/kms-logging.yaml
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

## 14. Upload the Project to GitLab

### Step 1: Create a GitLab Project

In GitLab:

1. Go to GitLab
2. Click `New project`
3. Choose `Create blank project`
4. Project name: `kubernetes-monitoring-stack`
5. Visibility: Public or Private
6. Do not initialize with README because this repo already has one
7. Click `Create project`

### Step 2: Initialize Git Locally

From the project folder:

```bash
cd "Kubernetes Monitoring Stack"
git init
git status
```

Set your identity if needed:

```bash
git config user.name "Your Name"
git config user.email "your-email@example.com"
```

### Step 3: Add and Commit Files

```bash
git add .
git status
git commit -m "Initial Kubernetes observability stack project"
```

### Step 4: Add GitLab Remote

Replace `YOUR_USERNAME` with your GitLab username or group name:

```bash
git remote add origin https://gitlab.com/YOUR_USERNAME/kubernetes-monitoring-stack.git
git branch -M main
```

Verify remote:

```bash
git remote -v
```

### Step 5: Push to GitLab

```bash
git push -u origin main
```

If GitLab asks for a password, use a GitLab Personal Access Token instead of your account password.

Create a token:

```text
GitLab -> User Settings -> Access Tokens -> Add new token
Scopes: read_repository, write_repository
```

Then push again:

```bash
git push -u origin main
```

## 15. Optional: Upload with GitLab CLI

Install and authenticate `glab`:

```bash
glab auth login
```

Create the repository and push:

```bash
git init
git add .
git commit -m "Initial Kubernetes observability stack project"
glab repo create kubernetes-monitoring-stack --private --source=. --remote=origin --push
```

Use `--public` instead of `--private` if you want a public portfolio repository.

## 16. Recommended GitLab Repository Description

```text
Production-like local Kubernetes observability lab using Prometheus, Grafana, Alertmanager, Elasticsearch, Logstash, Kibana, Fluent Bit, Docker, and Kind/Minikube.
```

## 17. Recommended GitLab Topics

```text
kubernetes
devops
observability
prometheus
grafana
alertmanager
elk
elasticsearch
kibana
fluent-bit
docker
kind
minikube
```

## 18. What to Show in an Interview

Show these files first:

```text
README.md
app/app.py
docker/Dockerfile
k8s/app/02-deployment.yaml
k8s/monitoring/02-prometheus-config.yaml
k8s/alerting/01-prometheus-alert-rules.yaml
k8s/logging/04-fluent-bit.yaml
dashboards/kubernetes-observability-dashboard.json
```

Then demonstrate:

```bash
kubectl get pods -n demo
kubectl get pods -n observability
curl http://localhost:5000/health
curl http://localhost:5000/metrics
./scripts/simulate-incident.sh errors
```

Explain the flow:

```text
Application metrics go to Prometheus.
Prometheus powers Grafana dashboards and sends alerts to Alertmanager.
Container logs go through Fluent Bit and Logstash into Elasticsearch.
Kibana is used to search logs during incidents.
```
