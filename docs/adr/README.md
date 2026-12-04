# Architecture Decision Records

Format after [Michael Nygard](https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions): context, options, decision, consequences.

| # | Decision | Status |
|---|---|---|
| [0001](0001-argo-cd-for-gitops.md) | Argo CD as the GitOps engine | Accepted |
| [0002](0002-terraform-bootstraps-gitops-owns-the-rest.md) | Terraform bootstraps the cluster and Argo CD; Git owns everything else | Accepted |
| [0003](0003-canary-with-metric-analysis.md) | Canary releases gated by Prometheus analysis of the canary pods only | Accepted |
| [0004](0004-immutable-content-addressed-config.md) | Immutable, content-addressed ConfigMaps | Accepted |
| [0005](0005-signed-images-verified-at-admission.md) | Keyless-signed images, verified at admission, failing closed | Accepted |
| [0006](0006-git-is-the-only-change-channel.md) | Git is the change channel; secrets come from an external store | Accepted |
| [0007](0007-lean-observability-for-a-laptop.md) | A lean monitoring stack, and what production adds | Accepted |
