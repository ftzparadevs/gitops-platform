# 0007. A lean monitoring stack, and what production adds

- Status: Accepted
- Date: 2026-12-03

## Context
The whole platform must run on a laptop with a few GB of RAM. kube-prometheus-stack (operator, Alertmanager, node-exporter, kube-state-metrics) is the production default but costs more than the rest of the platform combined.

## Decision
Plain Prometheus with annotation-based pod scraping (no operator), 2 days of in-memory retention, and Grafana with a sidecar that loads dashboards from labelled ConfigMaps. The switchyard chart ships its own dashboard as a ConfigMap, so dashboards are versioned with the service.

## Consequences
- The canary analysis needs only pod metrics, which this setup provides.
- Production adds: kube-prometheus-stack (ServiceMonitors, kube-state-metrics, node metrics), Alertmanager routing to on-call, SLO-based burn-rate alerts on switchyard's error ratio, persistent storage or remote write (Thanos/Mimir), and OpenTelemetry traces.
