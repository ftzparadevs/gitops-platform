variable "cluster_name" {
  description = "Name of the local kind cluster."
  type        = string
  default     = "platform"
}

variable "repo_url" {
  description = "Git repository Argo CD reconciles from. Point it at your fork to drive the platform with your own commits."
  type        = string
  default     = "https://github.com/ftzparadevs/gitops-platform.git"
}

variable "repo_revision" {
  description = "Branch, tag or commit Argo CD tracks."
  type        = string
  default     = "main"
}

variable "argocd_chart_version" {
  type    = string
  default = "10.20.4"
}

variable "argocd_apps_chart_version" {
  type    = string
  default = "2.0.10"
}
