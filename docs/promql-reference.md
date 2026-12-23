# PromQL Reference

## Availability

```promql
up{namespace="demo"}
app_up{job="kubernetes-pods", namespace="demo", app="observability-demo"}
min(app_up{job="kubernetes-pods", namespace="demo", app="observability-demo"})
```

## Traffic

Use the pod scrape job for application counters because the same pods are also discovered through their annotated Service.

```promql
sum(rate(http_requests_total{job="kubernetes-pods", namespace="demo", app="observability-demo"}[5m])) by (endpoint, http_status)
```

## Error Rate

```promql
100 * (sum(rate(http_requests_total{job="kubernetes-pods", namespace="demo", app="observability-demo", http_status=~"5.."}[5m])) or vector(0))
/
clamp_min(sum(rate(http_requests_total{job="kubernetes-pods", namespace="demo", app="observability-demo"}[5m])), 0.000001)
```

## CPU

Resource queries prefer container-level samples per pod and fall back to the pod-level cAdvisor sample when the runtime omits container/image labels. The left-hand side of PromQL `or` takes precedence for a matching pod.

```promql
(sum by (pod) (rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container!="", container!="POD", image!=""}[5m])) or sum by (pod) (rate(container_cpu_usage_seconds_total{namespace="demo", pod=~"observability-demo-.*", container=""}[5m])))
```

## Memory

```promql
(sum by (pod) (container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container!="", container!="POD", image!=""}) or sum by (pod) (container_memory_working_set_bytes{namespace="demo", pod=~"observability-demo-.*", container=""}))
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
