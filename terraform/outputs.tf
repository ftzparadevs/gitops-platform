output "kube_context" {
  description = "kubectl context for the new cluster."
  value       = "kind-${var.cluster_name}"
}
