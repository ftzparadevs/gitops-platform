# 0002. Terraform bootstraps the cluster and Argo CD; Git owns everything else

- Status: Accepted
- Date: 2026-12-03

## Context
Something has to create the cluster and install the GitOps controller before GitOps can work. A common failure mode is letting that bootstrap tool also manage applications, which leaves two sources of truth that fight over the same resources.

## Decision
- **Terraform** creates exactly three things: the cluster, Argo CD (Helm), and one root Application.
- The **root Application** (app of apps) syncs `platform/`, where each file is an Argo CD Application: Kyverno, policies, Argo Rollouts, Prometheus, Grafana, switchyard.
- **Sync waves** order them: admission control first (`-2`), then policies, the rollout controller and Prometheus (`-1`), then workloads (`1`). Argo CD stopped reporting child Application health in 1.8, which makes waves between Applications a no-op; a Lua health check in `argocd-cm` restores it, so the root waits for each wave to be Healthy.

## Consequences
- After `terraform apply`, Terraform never touches workloads again; `terraform destroy` is the only other operation.
- The cluster is reproducible from Git plus one command, and CI proves it on every push by building it from scratch (`e2e` job).
- Kind is the local stand-in. For EKS or GKE, only `terraform/main.tf` changes (cluster resource and provider auth); `platform/` stays the same.
- Terraform state is local here. A shared environment needs a remote backend with locking (S3 + DynamoDB, or GCS).
