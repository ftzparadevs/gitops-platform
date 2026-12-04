#!/usr/bin/env bash
# End-to-end test on a real cluster: the platform converges from Git, admission
# policies deny and admit what they should, a bad release is rolled back by the
# canary analysis, and a good release is promoted. Runs in CI on every push.
set -euo pipefail
ns=switchyard
log() { printf '\n\033[1m[e2e] %s\033[0m\n' "$*"; }
rollout() { kubectl -n $ns get rollout switchyard -o jsonpath="$1"; }

wait_for() { # $1 description, $2 timeout seconds, $3.. command that must succeed
  local desc=$1 timeout=$2; shift 2
  local end=$((SECONDS + timeout))
  until "$@" >/dev/null 2>&1; do
    if (( SECONDS > end )); then
      echo "timed out waiting for: $desc" >&2
      kubectl -n $ns get rollout,analysisrun,pods -o wide >&2 || true
      exit 1
    fi
    sleep 5
  done
  echo "ok: $desc"
}

is_phase() { [[ $(rollout '{.status.phase}') == "$1" ]]; }
is_aborted() { [[ $(rollout '{.status.abort}') == "true" ]]; }

log "platform converged"
wait_for "rollout healthy" 600 is_phase Healthy
stable_before=$(rollout '{.status.stableRS}')

log "admission policies"
out=$(./scripts/demo-admission.sh)
echo "$out"
# Exactly one of the four pods may be admitted: the signed release, pinned to its digest.
[[ $(grep -c '^   admitted' <<<"$out") == 1 ]] || { echo "expected exactly one admitted pod"; exit 1; }
grep -q "admitted, image: ghcr.io/ftzparadevs/switchyard:v0.1.0@sha256:" <<<"$out" || { echo "signed image not admitted or not pinned to digest"; exit 1; }

log "bad release must be aborted by analysis"
./scripts/release.sh bad
wait_for "canary aborted" 600 is_aborted
[[ $(rollout '{.status.stableRS}') == "$stable_before" ]] || { echo "stable changed during a failed release"; exit 1; }
kubectl -n $ns get analysisrun -o custom-columns=NAME:.metadata.name,PHASE:.status.phase

log "reset to Git"
./scripts/release.sh reset
wait_for "back to healthy" 300 is_phase Healthy

log "good release must be promoted"
./scripts/release.sh good
wait_for "new stable promoted" 900 bash -c "[[ \$(kubectl -n $ns get rollout switchyard -o jsonpath='{.status.stableRS}') != '$stable_before' ]] && [[ \$(kubectl -n $ns get rollout switchyard -o jsonpath='{.status.phase}') == Healthy ]]"
kubectl -n $ns get analysisrun -o custom-columns=NAME:.metadata.name,PHASE:.status.phase
log "all checks passed"
