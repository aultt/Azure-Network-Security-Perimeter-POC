# Offline: every provider is mocked, so no credentials or Azure calls are needed.
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-4000-8000-000000000001"
      object_id = "00000000-0000-4000-8000-000000000002"
    }
  }
  mock_data "azurerm_subscription" {
    defaults = { id = "/subscriptions/00000000-0000-4000-8000-000000000003" }
  }
  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example"
    }
  }
  mock_resource "azurerm_public_ip" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/publicIPAddresses/example"
    }
  }
  mock_resource "azurerm_nat_gateway" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/natGateways/example"
    }
  }
  mock_resource "azurerm_private_dns_zone" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/privateDnsZones/example"
    }
  }
  mock_resource "azurerm_eventhub_namespace" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.EventHub/namespaces/example"
    }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.OperationalInsights/workspaces/example"
    }
  }
  mock_resource "azurerm_application_insights" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Insights/components/example"
    }
  }
  mock_resource "azurerm_monitor_private_link_scope" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Insights/privateLinkScopes/example"
    }
  }
  mock_resource "azurerm_monitor_data_collection_endpoint" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Insights/dataCollectionEndpoints/example"
    }
  }
  mock_resource "azurerm_service_plan" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Web/serverFarms/example"
    }
  }
  mock_resource "azurerm_function_app_flex_consumption" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Web/sites/example"
    }
  }
  mock_resource "azurerm_storage_account" {
    defaults = {
      id                    = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Storage/storageAccounts/example"
      primary_blob_endpoint = "https://example.blob.core.windows.net/"
    }
  }
  mock_resource "azurerm_key_vault" {
    defaults = {
      id        = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.KeyVault/vaults/example"
      vault_uri = "https://example.vault.azure.net/"
    }
  }
  mock_resource "azurerm_key_vault_key" {
    defaults = {
      id             = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.KeyVault/vaults/example/keys/example"
      versionless_id = "https://example.vault.azure.net/keys/example"
    }
  }
  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.ManagedIdentity/userAssignedIdentities/example"
      principal_id = "00000000-0000-4000-8000-000000000004"
      client_id    = "00000000-0000-4000-8000-000000000005"
    }
  }
}
mock_provider "azapi" {
  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/example"
    }
  }
}
mock_provider "random" {}
mock_provider "time" {}

override_resource {
  target = module.poc.azapi_resource.nsp
  values = {
    id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/networkSecurityPerimeters/example"
  }
}
override_resource {
  target = module.poc.azapi_resource.nsp_profile
  values = {
    id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/networkSecurityPerimeters/example/profiles/default"
  }
}
override_resource {
  target = module.poc.module.vnet.module.virtual_network.module.subnet.azapi_resource.subnet
  values = {
    id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/example/subnets/example"
  }
}

run "defaults" {
  command = plan

  assert {
    condition     = output.deployed && output.nsp_access_mode == "Learning"
    error_message = "Defaults should deploy the stack in Learning mode."
  }
}

run "deploy_false_creates_nothing" {
  command = plan
  variables { deploy = false }

  assert {
    condition     = length(module.poc) == 0 && output.resource_group_name == null
    error_message = "deploy = false should plan no stack."
  }
}

run "enforced_mode" {
  command = plan
  variables {
    nsp_access_mode    = "Enforced"
    allowed_public_ips = ["203.0.113.10/32"]
  }

  assert {
    condition     = output.nsp_access_mode == "Enforced"
    error_message = "Enforced mode should reach the perimeter associations."
  }
}

run "optional_components_off" {
  command = plan
  variables {
    enable_key_vault = false
    enable_dcr       = false
    enable_sentinel  = false
  }

  assert {
    condition     = output.key_vault_id == null && output.data_collection_rule_id == null
    error_message = "Optional components should be absent when disabled."
  }
}

run "customer_managed_key" {
  command = plan
  variables { enable_storage_cmk = true }
}

run "rejects_bad_access_mode" {
  command = plan
  variables { nsp_access_mode = "Off" }
  expect_failures = [var.nsp_access_mode]
}

run "rejects_long_name_prefix" {
  command = plan
  variables { name_prefix = "waytoolongprefix" }
  expect_failures = [var.name_prefix]
}
