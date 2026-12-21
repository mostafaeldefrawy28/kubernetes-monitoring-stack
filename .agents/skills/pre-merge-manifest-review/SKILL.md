---
name: pre-merge-manifest-review
description: Pre-merge review for Kubernetes Monitoring Stack changes to manifests, Kustomize overlays, alert rules, the Grafana dashboard JSON or the shell scripts. Use before opening a pull request, and when asked whether a manifest, dashboard or deploy-script change is safe. Skip changes limited to the Flask demo app source or documentation with no manifest, dashboard or script impact.
---

# Pre-merge review (Kubernetes monitoring stack)

Read-only. Report findings; do not edit files unless asked. This repository has no CI, so the review and the render checks are the gate.

## Inputs

`git diff --stat main...HEAD` plus the diff. Review-worthy paths: `k8s/`, `dashboards/`, `scripts/`, `docker/`, `app/requirements.txt`.

## Step 1: render everything the diff touches

Run and keep the output:

- `kubectl kustomize k8s/app`
- `kubectl kustomize k8s/monitoring`
- `kubectl kustomize k8s/alerting`
- `kubectl kustomize k8s/logging`
- `python3 -m json.tool dashboards/kubernetes-observability-dashboard.json >/dev/null`
- `shellcheck scripts/*.sh` when a script changed

If kubectl is not installed, say the render did not run. A manifest change without a render is not reviewable.

## Step 2: manifests

- Every new file is referenced by the `kustomization.yaml` in its directory. An orphan file never reaches the cluster.
- Namespaces stay `demo` for the app and `observability` for the monitoring and alerting stack, matching `scripts/deploy.sh` and `scripts/verify.sh`.
- Resource requests and limits are present on anything that runs continuously; a new deployment without them is a finding.
- Probes exist on the app and on Prometheus/Grafana/Alertmanager; a new workload without a readiness probe is a finding.
- Images are referenced by a concrete tag, not `:latest`.
- No Secret with a real value, no kubeconfig, no token.

## Step 3: alerting and dashboards

- `k8s/alerting/01-prometheus-alert-rules.yaml` still parses as a PrometheusRule and every `expr` references a metric the stack exports.
- The Alertmanager target and webhook in `k8s/alerting/02-alertmanager-config.yaml` and `k8s/alerting/04-alert-webhook.yaml` still line up with the deployment and service in the same directory.
- Grafana dashboard JSON is valid, the `uid` is unchanged unless intended, and every panel query names a metric that exists.
- Scrape annotations (`prometheus.io/scrape`, `prometheus.io/port`) survive on the app Service.

## Step 4: scripts and the deploy path

- `scripts/deploy.sh` still applies `k8s/app`, `k8s/alerting`, `k8s/monitoring` in that order and still waits for rollout.
- No script gains a hardcoded context, namespace or kubeconfig path that the README does not document.
- `scripts/cleanup.sh` still targets only this project's namespaces and still requires confirmation where it did.
- Every script keeps `set -euo pipefail`.

## Output

| Severity | Finding | File:line | Why it matters | Suggested fix |

Then one line: `safe to open the PR: yes` or `no`.

Verdict rules: any Critical or High finding means `no`. A render that could not run means `no`, naming the missing tool. Otherwise `yes`, listing what rendered and what was skipped.
