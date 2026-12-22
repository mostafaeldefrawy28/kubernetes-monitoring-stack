# CV and interview notes

> Review the CV draft against actual lab evidence before publishing. The existing 30 percent troubleshooting estimate requires timed validation.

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
