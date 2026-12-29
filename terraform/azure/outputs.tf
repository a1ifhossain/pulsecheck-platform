output "cluster_name" {
  description = "Name of the AKS cluster"
  value       = module.cluster.name
}

output "registry_login_server" {
  description = "Address to push images to"
  value       = module.cluster.registry_login_server
}

output "key_vault_uri" {
  description = "Address of the Key Vault"
  value       = module.secrets.vault_uri
}
