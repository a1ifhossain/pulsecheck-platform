output "kubeconfig_path" {
  description = "Set KUBECONFIG to this path to use kubectl with the cluster"
  value       = kind_cluster.this.kubeconfig_path
}
