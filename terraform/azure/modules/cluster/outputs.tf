output "name" {
  description = "Name of the cluster"
  value       = azurerm_kubernetes_cluster.this.name
}

output "registry_login_server" {
  description = "Address of the container registry"
  value       = azurerm_container_registry.this.login_server
}

output "secrets_identity_object_id" {
  description = "Identity that reads secrets from Key Vault for the pods"
  value       = azurerm_kubernetes_cluster.this.key_vault_secrets_provider[0].secret_identity[0].object_id
}
