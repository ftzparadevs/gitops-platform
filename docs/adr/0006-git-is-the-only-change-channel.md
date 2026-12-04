# 0006. Git is the change channel; secrets come from an external store

- Status: Accepted
- Date: 2026-12-03

## Decision
Every change to the platform is a commit: a pull request to `charts/switchyard/values.yaml` is a release. Argo CD self-heals drift, so `kubectl edit` changes are reverted within minutes.

**One deliberate exception, for the demo only:** `scripts/release.sh` sets Helm parameters on the switchyard Application, and the root Application ignores differences on that one field. This lets anyone run the good/bad release scenarios on a clone without pushing commits. In a team setup the `ignoreDifferences` entry is removed.

**Secrets:** the demo key is a plain Secret rendered by the chart, which is acceptable only because it guards a mock provider. Real provider keys must not be in Git, even encrypted, when a managed store exists: use External Secrets Operator syncing from AWS Secrets Manager or Vault. SOPS with age is the fallback when there is no store.

## Consequences
- Audit trail and rollback come from Git history.
- Emergency changes still go through Git (a revert commit is the fastest safe rollback); break-glass access is a separate, logged path.
