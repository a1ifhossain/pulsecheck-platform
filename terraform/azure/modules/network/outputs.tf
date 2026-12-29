output "nodes_subnet_id" {
  description = "Subnet for the cluster nodes"
  value       = azurerm_subnet.nodes.id
}
