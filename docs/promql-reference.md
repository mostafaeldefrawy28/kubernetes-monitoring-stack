# PromQL Reference

## Availability

```promql
up{namespace="demo"}
app_up{namespace="demo", app="observability-demo"}
min(app_up{namespace="demo", app="observability-demo"})
```

## Traffic

```promql
sum(rate(http_requests_total{namespace="demo", app="observability-demo"}[5m])) by (endpoint, http_status)
```

## Error Rate

```promql
100 * sum(rate(http_requests_total{namespace="demo", app="observability-demo", http_status=~"5.."}[5m]))
/
clamp_min(sum(rate(http_requests_total{namespace="demo", app="observability-demo"}[5m])), 1)
```

## CPU

```promql
sum(rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}[5m])) by (pod)
```

## Memory

```promql
sum(container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container!="", image!=""}) by (pod)
```

## Restarts

```promql
sum(increase(kube_pod_container_status_restarts_total{namespace="demo"}[15m])) by (pod)
```

## Deployment Replicas

```promql
kube_deployment_spec_replicas{namespace="demo", deployment="observability-demo"}
kube_deployment_status_replicas_available{namespace="demo", deployment="observability-demo"}
```
