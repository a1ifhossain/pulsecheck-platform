# The same platform on Azure: AKS, a container registry and a Key Vault.

locals {
  suffix = "${var.name}-${var.environment}"
  tags = {
    project     = var.name
    environment = var.environment
    managed_by  = "terraform"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${local.suffix}"
  location = var.location
  tags     = local.tags
}

module "network" {
  source              = "./modules/network"
  suffix              = local.suffix
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
}

module "cluster" {
  source                 = "./modules/cluster"
  suffix                 = local.suffix
  location               = var.location
  resource_group_name    = azurerm_resource_group.this.name
  subnet_id              = module.network.nodes_subnet_id
  admin_group_object_ids = var.admin_group_object_ids
  admin_cidrs            = var.admin_cidrs
  node_size              = var.node_size
  max_nodes              = var.max_nodes
  tags                   = local.tags
}

module "secrets" {
  source              = "./modules/secrets"
  suffix              = local.suffix
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  tenant_id           = var.tenant_id
  subnet_id           = module.network.nodes_subnet_id
  admin_cidrs         = var.admin_cidrs
  reader_principal_id = module.cluster.secrets_identity_object_id
  tags                = local.tags
}

resource "azurerm_consumption_budget_resource_group" "this" {
  name              = "budget-${local.suffix}"
  resource_group_id = azurerm_resource_group.this.id
  amount            = var.monthly_budget
  time_grain        = "Monthly"

  time_period {
    start_date = var.budget_start_date
  }

  notification {
    enabled        = true
    operator       = "GreaterThan"
    threshold      = 80
    threshold_type = "Forecasted"
    contact_emails = var.budget_emails
  }
}
