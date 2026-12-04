#!/usr/bin/env bash
# Shows the admission policies on the live cluster (server-side dry run: nothing is created).
set -uo pipefail

try() { # $1 description, $2 image, $3 "limits" or "nolimits"
  local res='resources: {requests: {cpu: 10m, memory: 16Mi}, limits: {memory: 64Mi}}'
  [[ $3 == nolimits ]] && res='resources: {}'
  printf '\n== %s\n' "$1"
  kubectl apply --dry-run=server -o jsonpath='admitted, image: {.spec.containers[0].image}{"\n"}' -f - <<YAML 2>&1 | sed 's/^/   /'
apiVersion: v1
kind: Pod
metadata: {name: admission-demo, namespace: switchyard}
spec:
  securityContext: {runAsNonRoot: true, runAsUser: 65532, seccompProfile: {type: RuntimeDefault}}
  containers:
    - name: app
      image: $2
      $res
      securityContext: {allowPrivilegeEscalation: false, capabilities: {drop: [ALL]}}
YAML
}

try "unpinned image -> denied by disallow-latest-tag"            nginx:latest                                  limits
try "no resource limits -> denied by require-resources"           nginx:1.29                                    nolimits
try "our registry, never signed by a release -> denied"           ghcr.io/ftzparadevs/switchyard:v0.0.0-unsigned limits
try "signed release -> admitted, tag rewritten to verified digest" ghcr.io/ftzparadevs/switchyard:v0.1.0          limits
echo
