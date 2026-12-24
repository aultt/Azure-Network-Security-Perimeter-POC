provider "azurerm" {
  features {}

  # Shared-key auth is disabled on every storage account in this stack, so use
  # Entra ID for all storage data-plane operations.
  storage_use_azuread = true

  # Deploy with your own credentials (az login) or a service principal via the
  # standard ARM_* environment variables. subscription_id falls back to the
  # ARM_SUBSCRIPTION_ID env var when var.subscription_id is left null.
  subscription_id = var.subscription_id
}

provider "azapi" {}
