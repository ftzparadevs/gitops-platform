# 0003. Canary releases gated by Prometheus analysis of the canary pods only

- Status: Accepted
- Date: 2026-12-03

## Context
A Deployment's rolling update only checks readiness probes. A gateway can pass `/healthz` while returning 502 for every real request (a bad route, an expired key). The release process must judge the new version on real traffic and undo it without a human.

## Options
1. **RollingUpdate + alerts**: humans notice and roll back; the blast radius is everything.
2. **Blue/green**: all-or-nothing switch; needs double capacity and still judges on readiness unless analysis is added.
3. **Canary with automated analysis** (Argo Rollouts): shift a share of traffic, measure, continue or abort.

## Decision
Option 3. Steps: 25% → 50% → 75% → 100%, with pauses. A background `AnalysisRun` starts at the first pause and queries Prometheus every 20 s for the **canary's** 5xx ratio, selected by the `rollouts_pod_template_hash` label that the Prometheus pod scrape copies from the pod. Two measurements above 5% abort the rollout; the stable ReplicaSet keeps serving.

Two details that matter:
- **Measure the canary, not the service.** With 1 canary pod of 4, a 100% failing canary is a 25% aggregate error rate that a service-level SLO might absorb for a while; per-hash queries see 100%.
- **No traffic is not success.** The query divides by the request rate filtered to `> 0.5 req/s`, so an idle canary yields an empty result, which the template treats as inconclusive (retried up to 6 times), never as a pass.

## Consequences
- Without a traffic router, weights are approximated by replica counts (4 replicas: steps of 25%). Precise weights (1%, 5%) need a traffic router: Gateway API via the Argo Rollouts plugin, or a service mesh. That is the next step when traffic is real.
- An in-cluster synthetic load generator (`traffic` Deployment) supplies requests in this environment. In production, real traffic replaces it.
- A full rollout takes about 3 minutes, which is the price of judging on data.
