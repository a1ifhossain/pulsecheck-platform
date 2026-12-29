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

variable "subnet_id" {
  description = "Subnet for the nodes"
  type        = string
}

variable "admin_group_object_ids" {
  description = "Microsoft Entra groups that administer the cluster"
  type        = list(string)
}

variable "admin_cidrs" {
  description = "Address ranges that may reach the Kubernetes API"
  type        = list(string)
}

variable "node_size" {
  description = "VM size of the nodes"
  type        = string
}

variable "max_nodes" {
  description = "Upper limit for the autoscaler"
  type        = number
}
