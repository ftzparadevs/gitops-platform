#!/usr/bin/env bash
# Simulates a release by overriding Helm values on the switchyard Application.
#   good: changes a harmless config knob -> canary passes analysis -> promoted
#   bad:  routes all traffic to a failing provider -> analysis fails -> rolled back
# In a team this is a pull request to charts/switchyard/values.yaml (ADR 0006).
set -euo pipefail
kind=${1:?usage: release.sh good|bad|reset}

case "$kind" in
  good)  params='[{"name":"cacheTTL","value":"'"$((RANDOM % 50 + 5))"'m"}]' ;;
  bad)   params='[{"name":"simulateBadRelease","value":"true"}]' ;;
  reset) params='[]' ;;
  *) echo "unknown release type: $kind" >&2; exit 1 ;;
esac

kubectl -n argocd patch application switchyard --type merge \
  -p "{\"spec\":{\"source\":{\"helm\":{\"parameters\":$params}}}}"
echo "release '$kind' submitted. Watch it:"
echo "  make watch            (CLI)    or    make dashboards  -> http://localhost:3100 (Rollouts UI)"
