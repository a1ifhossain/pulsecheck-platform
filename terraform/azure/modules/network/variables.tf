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
