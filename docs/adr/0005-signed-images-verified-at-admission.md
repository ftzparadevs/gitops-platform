# 0005. Keyless-signed images, verified at admission, failing closed

- Status: Accepted
- Date: 2026-12-03

## Context
Anything that can push to the registry, or tamper with a tag, could otherwise get code into the cluster. Signing in CI only helps if the cluster refuses what is not signed.

## Decision
- The switchyard release workflow signs images with **Sigstore cosign, keyless**: GitHub's OIDC token identifies the workflow, Fulcio issues a short-lived certificate, the signature is logged in Rekor. There is no long-lived signing key to leak or rotate.
- A Kyverno **ImageValidatingPolicy** admits images from `ghcr.io/ftzparadevs/*` only if signed by a `release.yml` workflow of that org on a `v*` tag, and **rewrites the tag to the verified digest**, so the bytes that run are the bytes that were verified.
- `failurePolicy: Fail`: if verification cannot run (Rekor or the registry unreachable), the pod is not admitted.
- Kyverno 1.20 removed the legacy `ClusterPolicy` engine; all policies use the CEL-based `policies.kyverno.io/v1` types. They apply to namespaces labelled `platform.ftzparadevs.dev/policy=enforced`, set by Argo CD's `managedNamespaceMetadata`. Those namespaces also enforce the built-in **Pod Security Admission `restricted`** profile, so Kyverno does not reimplement what Kubernetes ships.

## Consequences
- Failing closed trades availability for integrity: a Sigstore outage blocks new pods (running pods are unaffected). For higher availability, run Kyverno with 3 replicas and consider a private TUF mirror.
- The admission webhook adds a registry and Rekor round trip to pod creation for matched images (cached by Kyverno).
- Third-party images (curl, Grafana) are not covered by the signature rule; pinning and an allow-list of registries would be the next policies.
