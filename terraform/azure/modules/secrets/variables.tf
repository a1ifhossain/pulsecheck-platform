variable "suffix" {
  description = "Project and environment, added to every name"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for everything in this module"
  type        = string
}

variable "tags" {
  description = "Tags for every resource"
  type        = map(string)
}

variable "tenant_id" {
  description = "Microsoft Entra tenant that owns the vault"
  type        = string
}

variable "reader_principal_id" {
  description = "Identity that may read secrets"
  type        = string
}

variable "subnet_id" {
  description = "Subnet that may reach the vault"
  type        = string
}

variable "admin_cidrs" {
  description = "Other address ranges that may reach the vault"
  type        = list(string)
}
