variable "subscription_id" {
  description = "Azure subscription to deploy into"
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant that owns the Key Vault"
  type        = string
}

variable "name" {
  description = "Short project name, used in every resource name"
  type        = string
  default     = "pulsecheck"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,11}$", var.name))
    error_message = "Use 3 to 12 lowercase letters and digits, starting with a letter."
  }
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging or prod."
  }
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "southeastasia"
}

variable "admin_group_object_ids" {
  description = "Microsoft Entra groups that administer the cluster"
  type        = list(string)

  validation {
    condition     = length(var.admin_group_object_ids) > 0
    error_message = "Local accounts are off, so at least one admin group is needed."
  }
}

variable "admin_cidrs" {
  description = "Address ranges that may reach the Kubernetes API and the Key Vault"
  type        = list(string)

  validation {
    condition     = length(var.admin_cidrs) > 0 && !contains(var.admin_cidrs, "0.0.0.0/0")
    error_message = "List specific ranges. The API must not be open to the whole internet."
  }
}

variable "node_size" {
  description = "VM size of the cluster nodes"
  type        = string
  default     = "Standard_B2s"
}

variable "max_nodes" {
  description = "Upper limit for the cluster autoscaler"
  type        = number
  default     = 3
}

variable "monthly_budget" {
  description = "Monthly budget in the billing currency"
  type        = number
  default     = 50
}

variable "budget_start_date" {
  description = "First day of the month the budget starts, for example 2027-01-01T00:00:00Z"
  type        = string
}

variable "budget_emails" {
  description = "Who to warn when spending gets close to the budget"
  type        = list(string)
}
