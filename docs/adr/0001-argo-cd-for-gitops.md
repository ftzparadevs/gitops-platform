# 0001. Argo CD as the GitOps engine

- Status: Accepted
- Date: 2026-12-03

## Context
The platform's desired state lives in Git and must be reconciled continuously: drift is reverted, and every change is a reviewable commit. The two CNCF-graduated options are Argo CD and Flux.

## Options
1. **Flux**: composable controllers (source, kustomize, helm), no UI by default, very Kubernetes-native.
2. **Argo CD**: an Application CRD, a UI that shows sync and health per resource, app-of-apps and ApplicationSets, and the same project as Argo Rollouts.

## Decision
Argo CD. The deciding factors were operational: the UI makes the state of a rollout and its analysis visible to people who are not on the platform team, and Argo Rollouts integrates with it natively (Rollout health, abort and promote from the UI).

## Consequences
- Argo CD holds cluster-admin-level credentials; its UI and API must sit behind SSO in a real deployment (Dex is disabled here, local admin only).
- Application health for child Applications must be restored with a Lua health check for sync waves to order them (see ADR 0002).
- Flux would be equally valid; nothing in `charts/` or `policies/` depends on Argo CD.
