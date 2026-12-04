# Terraform owns only what must exist before GitOps can start: the cluster and
# Argo CD itself. Everything else is reconciled by Argo CD from Git (ADR 0002).

resource "kind_cluster" "this" {
  name           = var.cluster_name
  wait_for_ready = true

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"
    node {
      role = "control-plane"
    }
  }
}

provider "helm" {
  kubernetes = {
    host                   = kind_cluster.this.endpoint
    cluster_ca_certificate = kind_cluster.this.cluster_ca_certificate
    client_certificate     = kind_cluster.this.client_certificate
    client_key             = kind_cluster.this.client_key
  }
}

resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  wait             = true
  timeout          = 600

  values = [yamlencode({
    dex            = { enabled = false } # local admin only; SSO via OIDC in production
    notifications  = { enabled = false }
    applicationSet = { replicas = 1 }
    configs = {
      params = { "server.insecure" = true } # TLS terminates at the port-forward / ingress
      cm = {
        # Argo CD stopped assessing child Application health in 1.8, which makes
        # sync waves between Applications meaningless. Restore it so the root app
        # waits for Kyverno and Prometheus before deploying workloads.
        "resource.customizations.health.argoproj.io_Application" = <<-LUA
          hs = {}
          hs.status = "Progressing"
          hs.message = ""
          if obj.status ~= nil and obj.status.health ~= nil then
            hs.status = obj.status.health.status
            if obj.status.health.message ~= nil then
              hs.message = obj.status.health.message
            end
          end
          return hs
        LUA
      }
    }
  })]
}

# App of apps: one root Application that syncs every manifest under platform/.
resource "helm_release" "root" {
  name       = "root"
  namespace  = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version

  values = [yamlencode({
    applications = {
      root = {
        namespace  = "argocd"
        project    = "default"
        finalizers = ["resources-finalizer.argocd.argoproj.io"]
        source = {
          repoURL        = var.repo_url
          targetRevision = var.repo_revision
          path           = "platform"
        }
        destination = { server = "https://kubernetes.default.svc", namespace = "argocd" }
        syncPolicy = {
          automated   = { prune = true, selfHeal = true }
          syncOptions = ["RespectIgnoreDifferences=true"]
        }
        # Helm parameter overrides on child apps are the demo's "release channel"
        # (scripts/). The root app must not revert them. In a team setup this list
        # stays empty and every change arrives as a pull request (ADR 0006).
        ignoreDifferences = [{
          group        = "argoproj.io"
          kind         = "Application"
          jsonPointers = ["/spec/source/helm/parameters"]
        }]
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
