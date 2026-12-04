SHELL := /bin/bash
export KUBECONFIG ?= $(HOME)/.kube/config
CTX := kind-platform

.PHONY: up down status watch dashboards release-good release-bad release-reset demo-admission lint test

up:                 ## create the cluster, install Argo CD, hand over to GitOps
	cd terraform && terraform init -input=false && terraform apply -auto-approve
	kubectl config use-context $(CTX)
	@echo "Waiting for the platform to converge (Argo CD syncs everything from Git)..."
	kubectl -n argocd wait application/root --for=jsonpath='{.status.health.status}'=Healthy --timeout=15m
	@$(MAKE) --no-print-directory status

down:               ## delete everything
	cd terraform && terraform destroy -auto-approve

status:             ## Argo CD applications and the switchyard rollout
	@kubectl -n argocd get applications -o custom-columns=APP:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status,WAVE:.metadata.annotations.argocd\\.argoproj\\.io/sync-wave
	@echo; kubectl -n switchyard get rollout switchyard -o wide 2>/dev/null || true

watch:              ## follow the canary: steps, weights and analysis runs
	@watch -n2 'kubectl -n switchyard get rollout switchyard -o custom-columns=PHASE:.status.phase,STEP:.status.currentStepIndex,WEIGHT:.status.canary.weights.canary.weight,MSG:.status.message; echo; kubectl -n switchyard get analysisrun --sort-by=.metadata.creationTimestamp | tail -5; echo; kubectl -n switchyard get pods -L rollouts-pod-template-hash'

dashboards:         ## Argo CD :8080, Rollouts UI :3100, Grafana :3000, Prometheus :9090
	@echo "Argo CD admin password: $$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"
	kubectl -n argocd port-forward svc/argocd-server 8080:80 & \
	kubectl -n argo-rollouts port-forward svc/argo-rollouts-dashboard 3100:3100 & \
	kubectl -n monitoring port-forward svc/grafana 3000:80 & \
	kubectl -n monitoring port-forward svc/prometheus-server 9090:80 & \
	wait

release-good:       ## canary with a harmless change: promoted after analysis
	./scripts/release.sh good

release-bad:        ## canary with a broken config: analysis fails, automatic rollback
	./scripts/release.sh bad

release-reset:      ## clear demo overrides (back to what Git says)
	./scripts/release.sh reset

demo-admission:     ## show Kyverno + Pod Security denying and admitting pods
	./scripts/demo-admission.sh

lint:               ## everything CI runs, locally
	cd terraform && terraform fmt -check -recursive && terraform init -backend=false -input=false >/dev/null && terraform validate
	helm lint charts/switchyard
	helm template switchyard charts/switchyard | docker run --rm -i ghcr.io/yannh/kubeconform:v0.7.0 -strict -summary \
	  -schema-location default -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' -

test:               ## policy unit tests
	docker run --rm -v "$(PWD)/policies:/policies" ghcr.io/kyverno/kyverno-cli:v1.20.0 test /policies/tests
