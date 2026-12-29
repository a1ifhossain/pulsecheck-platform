# Runs a full plan and apply against a mocked Azure, so it needs no account and
# costs nothing. Run with: terraform test

mock_provider "azurerm" {
  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    }
  }
  mock_resource "azurerm_subnet" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-nodes"
    }
  }
  mock_resource "azurerm_network_security_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Network/networkSecurityGroups/nsg-test"
    }
  }
  mock_resource "azurerm_container_registry" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ContainerRegistry/registries/acrtest"
    }
  }
  mock_resource "azurerm_key_vault" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.KeyVault/vaults/kv-test"
    }
  }
  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-test"
      client_id    = "11111111-1111-1111-1111-111111111111"
      principal_id = "22222222-2222-2222-2222-222222222222"
    }
  }
  mock_resource "azurerm_kubernetes_cluster" {
    defaults = {
      key_vault_secrets_provider = {
        secret_identity = [{
          client_id                 = "44444444-4444-4444-4444-444444444444"
          object_id                 = "55555555-5555-5555-5555-555555555555"
          user_assigned_identity_id = ""
        }]
      }
    }
  }
}

variables {
  subscription_id        = "00000000-0000-0000-0000-000000000000"
  tenant_id              = "00000000-0000-0000-0000-000000000000"
  admin_group_object_ids = ["33333333-3333-3333-3333-333333333333"]
  admin_cidrs            = ["203.0.113.10/32"]
  budget_start_date      = "2027-01-01T00:00:00Z"
  budget_emails          = ["ops@example.com"]
}

run "builds_the_platform" {
  assert {
    condition     = output.cluster_name == "aks-pulsecheck-dev"
    error_message = "The cluster name does not follow the naming rule."
  }
}

run "cluster_is_locked_down" {
  module {
    source = "./modules/cluster"
  }

  variables {
    suffix              = "pulsecheck-dev"
    location            = "southeastasia"
    resource_group_name = "rg-test"
    subnet_id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-nodes"
    node_size           = "Standard_B2s"
    max_nodes           = 3
    tags                = {}
  }

  assert {
    condition     = azurerm_kubernetes_cluster.this.local_account_disabled
    error_message = "Shared admin credentials must stay off."
  }
  assert {
    condition     = !azurerm_container_registry.this.admin_enabled
    error_message = "The registry admin account must stay off."
  }
  assert {
    condition     = azurerm_role_assignment.pull_images.role_definition_name == "AcrPull"
    error_message = "Nodes must not get more than pull access."
  }
  assert {
    condition     = azurerm_role_assignment.pull_images.principal_id == "22222222-2222-2222-2222-222222222222"
    error_message = "Pull access must go to the node identity."
  }
}

run "rejects_an_api_open_to_the_internet" {
  command = plan

  variables {
    admin_cidrs = ["0.0.0.0/0"]
  }

  expect_failures = [var.admin_cidrs]
}

run "rejects_an_unknown_environment" {
  command = plan

  variables {
    environment = "production"
  }

  expect_failures = [var.environment]
}
