# Runbook: canary aborted

**Signal:** Rollout `switchyard` phase `Degraded`, message `RolloutAborted`; an AnalysisRun in phase `Failed`.
**User impact:** none expected. Traffic is back on the stable ReplicaSet as soon as the abort happens; only the share routed to the canary during the analysis window saw errors.

## 1. Confirm stable is serving
```bash
kubectl -n switchyard get rollout switchyard -o jsonpath='{.status.stableRS}{"\n"}'
kubectl -n switchyard get pods -L rollouts-pod-template-hash
```
All Ready pods should carry the stable hash.

## 2. Find out why the analysis failed
```bash
kubectl -n switchyard get analysisrun --sort-by=.metadata.creationTimestamp
kubectl -n switchyard get analysisrun <name> -o jsonpath='{range .status.metricResults[*].measurements[*]}{.value}{"  "}{.phase}{"\n"}{end}'
```
Then look at what the canary returned, in Grafana (`switchyard` dashboard, "Upstream attempts by outcome") or Prometheus:
```promql
sum by (code) (rate(switchyard_requests_total{rollouts_pod_template_hash="<canary hash>"}[5m]))
```
Typical causes: a route pointing at a provider that rejects the request, a bad provider key, a config typo that passed validation but changes behavior.

## 3. Fix forward or revert
- Revert the commit that changed `charts/switchyard/` (fastest), or push a fix.
- Argo CD syncs the new desired state; the Rollout starts a new canary from the stable version.
- Do **not** run `kubectl argo rollouts promote --full` on an aborted rollout to "get it through": that skips the analysis that just caught the problem.

## 4. Afterwards
If the analysis should have caught it earlier or did not catch something, change `charts/switchyard/templates/analysis.yaml` in the same PR as the fix.
