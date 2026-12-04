# Runbook: pod creation denied by admission policy

**Signal:** ReplicaSet events `FailedCreate ... admission webhook ... denied the request`; a Rollout stuck progressing with fewer pods than desired.

```bash
kubectl -n switchyard get events --field-selector reason=FailedCreate --sort-by=.lastTimestamp | tail
```

| Message contains | Cause | Fix |
|---|---|---|
| `not signed by a ftzparadevs release workflow` | Image built outside the release workflow, or a tag that was never released | Release through `release.yml` (tag `v*`); never push images by hand |
| `failed to ... rekor` / timeouts | Sigstore or registry unreachable; the policy fails closed | Check egress and https://status.sigstore.dev; running pods are unaffected |
| `pinned tag or digest` | `:latest` or no tag | Use a release tag |
| `cpu and memory requests and a memory limit` | Missing resources | Add requests and a memory limit to the container |
| `violates PodSecurity "restricted"` | Pod Security Admission | Run as non-root, drop all capabilities, `seccompProfile: RuntimeDefault`, no privilege escalation |

Do not label a namespace out of `platform.ftzparadevs.dev/policy=enforced` to unblock a deploy. If a policy is wrong, change it in `policies/` with a test in `policies/tests/`.
