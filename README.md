<div align="center">

# gitops-platform

**A Kubernetes platform you can rebuild from Git with one command,
where a bad release rolls itself back and unsigned code cannot run.**

[![ci](https://github.com/ftzparadevs/gitops-platform/actions/workflows/ci.yml/badge.svg)](https://github.com/ftzparadevs/gitops-platform/actions/workflows/ci.yml)
![Argo CD](https://img.shields.io/badge/Argo%20CD-3.6-EF7B4D?logo=argo)
![Kyverno](https://img.shields.io/badge/Kyverno-1.20%20CEL-2C6EBE)
![Terraform](https://img.shields.io/badge/Terraform-1.17-844FBA?logo=terraform)
[![license](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

</div>

```
terraform apply  →  Argo CD  →  everything else from Git
signed images only  ·  canary judged by Prometheus  ·  automatic rollback  ·  e2e-tested in CI on a real cluster
```

---

## What it shows

| Practice | How it is done here |
|---|---|
| **GitOps** | Terraform creates only the cluster and Argo CD. One root Application syncs `platform/`, and Argo CD owns every other resource, ordered by sync waves. |
| **Progressive delivery** | [switchyard](https://github.com/ftzparadevs/switchyard), an LLM gateway, ships as an Argo Rollouts canary (25 → 50 → 75 → 100%). Prometheus judges the **canary pods only**; two bad measurements abort and traffic returns to stable. |
| **Supply-chain security** | The image is signed keyless (Sigstore) by the release workflow. A Kyverno `ImageValidatingPolicy` admits only that signature and rewrites the tag to the verified digest. |
| **Policy as code** | CEL-based Kyverno policies (no `:latest`, requests and memory limits required) with unit tests, plus Pod Security Admission `restricted` on workload namespaces. |
| **Safe config changes** | Immutable, content-addressed ConfigMaps: a canary's config can never leak into stable pods. |
| **Proven, not claimed** | Every push builds the whole platform from scratch on a kind cluster in CI, ships a bad release (must be rolled back) and a good one (must be promoted). |

## Architecture

```mermaid
flowchart TB
    dev([git push]) --> gh[(GitHub<br/>this repo)]
    tf[terraform apply] --> kind[kind cluster]
    tf --> argocd[Argo CD]
    tf --> root[root Application]
    gh -. reconciled by .-> argocd
    root --> w2["wave -2: Kyverno"]
    root --> w1["wave -1: policies · Argo Rollouts · Prometheus"]
    root --> w0["Grafana"]
    root --> wp1["wave 1: switchyard"]

    subgraph ns [namespace switchyard · PSA restricted · Kyverno enforced]
      ro[Rollout] --> stable[stable pods]
      ro --> canary[canary pods]
      traffic[traffic generator] --> svc[Service] --> stable & canary
    end
    wp1 --> ro
    prom[(Prometheus)] -- scrapes --> stable & canary
    ar[AnalysisRun<br/>5xx ratio of canary hash] -- queries --> prom
    ar -- abort / promote --> ro
    ghcr[(ghcr.io<br/>signed image)] --> kyv{Kyverno<br/>verify signature,<br/>pin digest}
    kyv --> canary
```

## A release, step by step

```mermaid
sequenceDiagram
    participant G as Git / values.yaml
    participant A as Argo CD
    participant R as Argo Rollouts
    participant K as Kyverno
    participant P as Prometheus
    G->>A: commit (new config or image)
    A->>R: Rollout spec changed (new pod-template hash)
    R->>K: create canary pod
    K-->>R: admitted (signature ok, tag → digest)
    R->>R: setWeight 25%, pause
    loop every 20s
        R->>P: 5xx ratio for the canary hash
        P-->>R: 0.00 (good) / 1.00 (bad)
    end
    alt two bad measurements
        R->>R: abort, scale canary to 0, stable keeps 100%
    else analysis keeps passing
        R->>R: 50% → 75% → 100%, canary becomes stable
    end
```

## Quick start

Requirements: Docker, Terraform ≥ 1.9, kubectl, about 4 GB of free RAM.

```bash
git clone https://github.com/ftzparadevs/gitops-platform && cd gitops-platform
make up            # cluster + Argo CD, then GitOps converges everything (~5 min)
make dashboards    # Argo CD :8080 · Rollouts :3100 · Grafana :3000 · Prometheus :9090
```

Then break things on purpose:

```bash
make release-bad     # canary routes to a failing provider -> analysis fails -> automatic rollback
make watch           # follow steps, weights and AnalysisRuns live
make release-reset   # back to what Git says
make release-good    # harmless config change -> canary passes -> promoted
make demo-admission  # policies deny :latest, missing limits and unsigned images; admit the signed release
```

`make down` deletes everything. To drive the platform with your own commits, fork and run `terraform apply -var repo_url=https://github.com/<you>/gitops-platform.git`.

## Repository layout

```
terraform/         cluster + Argo CD + root Application (the only imperative step)
platform/          one Argo CD Application per component, ordered by sync waves
charts/switchyard/ Rollout, AnalysisTemplate, Services, immutable ConfigMap, PDB, dashboard
policies/          Kyverno CEL policies + tests/ (kyverno test)
scripts/           release simulator, admission demo, e2e test
docs/adr/          architecture decision records
docs/runbooks/     what to do when the canary aborts or a pod is denied
```

## Design decisions

- [0001](docs/adr/0001-argo-cd-for-gitops.md) Argo CD as the GitOps engine
- [0002](docs/adr/0002-terraform-bootstraps-gitops-owns-the-rest.md) Terraform bootstraps, Git owns everything else; sync waves that actually wait
- [0003](docs/adr/0003-canary-with-metric-analysis.md) Canary analysis on the canary pods only, and why "no traffic" is not a pass
- [0004](docs/adr/0004-immutable-content-addressed-config.md) Immutable, content-addressed config
- [0005](docs/adr/0005-signed-images-verified-at-admission.md) Keyless signatures verified at admission, failing closed
- [0006](docs/adr/0006-git-is-the-only-change-channel.md) Git as the change channel; secrets from an external store
- [0007](docs/adr/0007-lean-observability-for-a-laptop.md) A lean monitoring stack, and what production adds

## Runbooks

- [Canary aborted](docs/runbooks/canary-aborted.md)
- [Pod creation denied by admission policy](docs/runbooks/pod-admission-denied.md)

## CI

| Job | What it proves |
|---|---|
| `lint` | `terraform fmt/validate`, `helm lint`, kubeconform against Kubernetes and CRD schemas (both release variants), Kyverno policy unit tests |
| `e2e` | A kind cluster built from this exact commit converges through Argo CD; admission denies 3 bad pods (`:latest`, no limits, an image no release produced) and admits the signed release pinned to its digest; a bad release is aborted with stable untouched; a good release is promoted |

### Output of the last e2e run (abridged)

```
[e2e] admission policies
== unpinned image -> denied by disallow-latest-tag
   denied the request: Policy disallow-latest-tag failed: images must use a pinned tag or digest
== no resource limits -> denied by require-resources
   denied the request: Policy require-resources failed: every container needs cpu and memory requests and a memory limit
== our registry, tag no release produced -> denied
   denied the request: Policy verify-image-signatures error: ... manifest unknown
== signed release -> admitted, tag rewritten to verified digest
   admitted, image: ghcr.io/ftzparadevs/switchyard:v0.1.0@sha256:e5125e37737e...
[e2e] bad release must be aborted by analysis
ok: canary aborted                      switchyard-56f497c984-2   Failed
[e2e] good release must be promoted
ok: new stable promoted                 switchyard-dc96b4957-4    Successful
[e2e] all checks passed
```

## Roadmap

- [ ] e2e case with a real, existing but unsigned image in the registry (today the denial case uses a tag no release produced)
- [ ] Gateway API traffic router for precise canary weights (1%, 5%) instead of replica ratios
- [ ] External Secrets Operator for provider keys
- [ ] kube-prometheus-stack, SLO burn-rate alerts, Alertmanager
- [ ] EKS variant of `terraform/` with a remote state backend
- [ ] ApplicationSet for per-environment overlays (dev / staging / prod)

## Prior art

Patterns studied while building this, all worth reading:
[argoproj/argocd-example-apps](https://github.com/argoproj/argocd-example-apps) (app of apps),
[argoproj/argo-rollouts](https://github.com/argoproj/argo-rollouts) (analysis examples),
[kyverno/policies](https://github.com/kyverno/policies),
[onedr0p/cluster-template](https://github.com/onedr0p/cluster-template) and
[fluxcd/flux2-kustomize-helm-example](https://github.com/fluxcd/flux2-kustomize-helm-example) (repository structure).

## License

[MIT](LICENSE)
