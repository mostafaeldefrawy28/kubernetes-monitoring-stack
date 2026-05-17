# Incident Runbook

## First Checks

```bash
kubectl get pods -n demo -o wide
kubectl get pods -n observability -o wide
kubectl get events -A --sort-by=.lastTimestamp | tail -30
```

## Application Down

```bash
kubectl get deploy observability-demo -n demo
kubectl describe deploy observability-demo -n demo
kubectl describe pods -n demo -l app=observability-demo
kubectl logs -n demo -l app=observability-demo --tail=100
```

Prometheus checks:

```promql
kube_deployment_status_replicas_available{namespace="demo", deployment="observability-demo"}
up{namespace="demo", app="observability-demo"}
```

## High CPU

```bash
kubectl top pods -n demo
kubectl describe hpa observability-demo -n demo
```

Prometheus check:

```promql
sum(rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}[5m])) by (pod)
```

## High Memory

```bash
kubectl top pods -n demo
kubectl describe pods -n demo -l app=observability-demo
```

Prometheus check:

```promql
sum(container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}) by (pod)
```

## Error Spike

```bash
kubectl logs -n demo -l app=observability-demo --tail=200
```

Kibana KQL:

```text
kubernetes.namespace_name: "demo" and log: "ERROR"
tags: "application_error"
tags: "http_5xx"
```
