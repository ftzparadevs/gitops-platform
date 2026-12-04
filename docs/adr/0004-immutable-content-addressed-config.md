# 0004. Immutable, content-addressed ConfigMaps

- Status: Accepted
- Date: 2026-12-03

## Context
switchyard reads its config at startup. If a canary's config change is written into the same ConfigMap the stable pods use, any stable pod that restarts during the canary (eviction, OOM, node drain) silently picks up the unreleased config. The canary analysis then judges the wrong population, and a rollback does not restore the old config.

## Decision
The ConfigMap name is suffixed with a hash of its content (`switchyard-config-<sha256[:10]>`), marked `immutable: true`, and referenced from the pod template. A config change therefore produces a new pod template hash, which is what starts a canary at all. Old ConfigMaps carry `argocd.argoproj.io/sync-options: Prune=false` so a stable ReplicaSet never loses the config it runs on.

## Consequences
- Rollback restores code and config together, because they are one revision.
- Immutable ConfigMaps are not watched by the kubelet, which also reduces API server load.
- Old ConfigMaps accumulate. Cleanup is a periodic job that deletes `switchyard-config-*` not referenced by any ReplicaSet in `revisionHistoryLimit`. Not implemented yet; the volume is a few KB per release.
