# ─────────────────────────────────────────────────────────────────────────────
# Storage account — PUBLIC (public_network_access_enabled = true) in the DATA
# region (var.data_location, e.g. East US 2, alongside the Event Hub + LAW) and
# governed by the Network Security Perimeter (see nsp.tf). This is the "public
# storage account inside an NSP" half of the POC.
#
# This account is public-facing ONLY (a demo blob container). The Function App's
# runtime storage lives in a SEPARATE, private account (azurerm_storage_account.func
# below) so the Function's control storage is never exposed publicly.
#
# The account firewall is left permissive (default_action = Allow) on purpose —
# the NSP is the perimeter/security boundary in this design, not the classic
# storage IP firewall.
# ─────────────────────────────────────────────────────────────────────────────

resource "random_string" "storage_suffix" {
  length  = 6
  upper   = false
  special = false
  numeric = true
}

resource "azurerm_storage_account" "poc" {
  name                     = "st${var.name_prefix}${random_string.storage_suffix.result}"
  location                 = var.data_location
  resource_group_name      = azurerm_resource_group.poc.name
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  min_tls_version          = "TLS1_2"

  # Never allow a container to be opened to anonymous reads.
  allow_nested_items_to_be_public = false

  # Public endpoint reachable at create; when var.storage_secured_by_perimeter
  # is true (default) the azapi_update_resource below then sets publicNetworkAccess
  # to 'SecuredByPerimeter' so the NSP becomes the SOLE authority for public access
  # (the account's own firewall/default_action is no longer a fallback). azurerm
  # exposes only a bool here, so that third state is set via azapi and this
  # attribute is ignored (see lifecycle below).
  public_network_access_enabled = true

  # Shared-key auth is DISABLED. All data-plane access (Terraform + the Function's
  # UAMI) goes through Entra ID / RBAC instead of account keys.
  shared_access_key_enabled = false

  # User-assigned identity used to wrap/unwrap the customer-managed key (CMK)
  # from Key Vault (see keyvault.tf). Only attached when CMK is enabled. A UAMI
  # (not system-assigned) keeps the CMK role assignment plan-safe.
  dynamic "identity" {
    for_each = var.enable_key_vault && var.enable_storage_cmk ? [1] : []
    content {
      type         = "UserAssigned"
      identity_ids = [azurerm_user_assigned_identity.storage_cmk[0].id]
    }
  }

  tags = var.tags

  # publicNetworkAccess is driven to 'SecuredByPerimeter' via
  # azapi_update_resource.storage_secured_by_perimeter (azurerm's bool can't
  # express that third state); ignore it here so the two don't fight.
  lifecycle {
    ignore_changes = [public_network_access_enabled]
  }
}

# Delegate the public account's public-network access ENTIRELY to the NSP by
# setting publicNetworkAccess = 'SecuredByPerimeter'. azurerm only exposes a bool
# (Enabled/Disabled), so the third state is applied via azapi. Requires the
# account to be an NSP member first (assoc-storage). When enabled, the NSP is the
# sole gate for public access — the account firewall (default_action) is bypassed.
resource "azapi_update_resource" "storage_secured_by_perimeter" {
  count       = var.storage_secured_by_perimeter ? 1 : 0
  type        = "Microsoft.Storage/storageAccounts@2023-05-01"
  resource_id = azurerm_storage_account.poc.id

  body = {
    properties = {
      publicNetworkAccess = "SecuredByPerimeter"
    }
  }

  depends_on = [azapi_resource.nsp_assoc_storage]
}

# Customer-managed key (encryption at rest). Applied as a standalone resource so the storage identity's
# Key Vault crypto role assignment (keyvault.tf) is guaranteed to exist first,
# avoiding the create-time deadlock a nested customer_managed_key block causes.
resource "azurerm_storage_account_customer_managed_key" "poc" {
  count = var.enable_key_vault && var.enable_storage_cmk ? 1 : 0

  storage_account_id        = azurerm_storage_account.poc.id
  key_vault_key_id          = azurerm_key_vault_key.storage_cmk[0].versionless_id
  user_assigned_identity_id = azurerm_user_assigned_identity.storage_cmk[0].id

  depends_on = [time_sleep.wait_storage_kv_rbac]
}

# The deploying principal needs data-plane RBAC to create containers over AAD
# (shared key is disabled). Owner does NOT include blob-data access by default.
resource "azurerm_role_assignment" "tf_storage_blob" {
  scope                = azurerm_storage_account.poc.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

# RBAC is eventually consistent — wait before creating containers over AAD.
resource "time_sleep" "wait_storage_rbac" {
  depends_on      = [azurerm_role_assignment.tf_storage_blob]
  create_duration = "60s"
}

resource "azurerm_storage_container" "demo" {
  name                  = "poc-data"
  storage_account_id    = azurerm_storage_account.poc.id
  container_access_type = "private"
  depends_on            = [time_sleep.wait_storage_rbac]
}

# ─────────────────────────────────────────────────────────────────────────────
# Function storage account — PRIVATE, dedicated to the Function App's runtime
# (AzureWebJobsStorage: the app-package deployment container plus the runtime's
# azure-webjobs-* host / secrets / Event Hub checkpoint containers). Kept SEPARATE
# from the public NSP-governed account above so the Function's control storage is
# never publicly reachable.
#
# public_network_access is disabled, so
# the Function reaches it ONLY over private endpoints (blob + queue + table) from
# snet-privatelink. Shared-key is disabled — the UAMI uses Entra-ID / RBAC.
# ─────────────────────────────────────────────────────────────────────────────

resource "azurerm_storage_account" "func" {
  name                     = "st${var.name_prefix}fn${random_string.storage_suffix.result}"
  location                 = var.location
  resource_group_name      = azurerm_resource_group.poc.name
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  min_tls_version          = "TLS1_2"

  # Never allow a container to be opened to anonymous reads.
  allow_nested_items_to_be_public = false

  # Private only — reachable from the VNet via private endpoints, never public.
  public_network_access_enabled = false
  shared_access_key_enabled     = false

  tags = var.tags
}

# Private DNS zones for the Function storage account's queue + table endpoints
# (blob reuses the privatelink.blob zone already created for AMPLS in monitoring.tf).
locals {
  func_storage_dns_zones = [
    "privatelink.queue.core.windows.net",
    "privatelink.table.core.windows.net",
  ]
}

resource "azurerm_private_dns_zone" "func_storage" {
  for_each            = toset(local.func_storage_dns_zones)
  name                = each.value
  resource_group_name = azurerm_resource_group.poc.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "func_storage" {
  for_each              = azurerm_private_dns_zone.func_storage
  name                  = "link-${replace(each.key, ".", "-")}"
  resource_group_name   = azurerm_resource_group.poc.name
  private_dns_zone_name = each.value.name
  virtual_network_id    = module.vnet.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

# Blob / queue / table private endpoints for the Function storage account. The
# Functions host uses all three sub-services for AzureWebJobsStorage; with the
# account private, each needs a PE so the VNet-integrated worker can reach it.
module "func_storage_blob_pe" {
  source               = "../private-endpoint"
  name                 = "pe-stfn-${var.name_prefix}-blob"
  location             = var.location
  resource_group_name  = azurerm_resource_group.poc.name
  subnet_id            = local.privatelink_subnet_id
  target_resource_id   = azurerm_storage_account.func.id
  subresource_name     = "blob"
  private_dns_zone_ids = [azurerm_private_dns_zone.monitor["privatelink.blob.core.windows.net"].id]
  tags                 = var.tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.monitor]
}

module "func_storage_queue_pe" {
  source               = "../private-endpoint"
  name                 = "pe-stfn-${var.name_prefix}-queue"
  location             = var.location
  resource_group_name  = azurerm_resource_group.poc.name
  subnet_id            = local.privatelink_subnet_id
  target_resource_id   = azurerm_storage_account.func.id
  subresource_name     = "queue"
  private_dns_zone_ids = [azurerm_private_dns_zone.func_storage["privatelink.queue.core.windows.net"].id]
  tags                 = var.tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.func_storage]
}

module "func_storage_table_pe" {
  source               = "../private-endpoint"
  name                 = "pe-stfn-${var.name_prefix}-table"
  location             = var.location
  resource_group_name  = azurerm_resource_group.poc.name
  subnet_id            = local.privatelink_subnet_id
  target_resource_id   = azurerm_storage_account.func.id
  subresource_name     = "table"
  private_dns_zone_ids = [azurerm_private_dns_zone.func_storage["privatelink.table.core.windows.net"].id]
  tags                 = var.tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.func_storage]
}

# Flex Consumption deployment package container on the PRIVATE Function storage
# account. Created via the MANAGEMENT plane (azapi) because Terraform runs
# outside the VNet and cannot reach the private data-plane endpoint. The
# azure-webjobs-* containers are auto-created by the host at runtime via the UAMI.
resource "azapi_resource" "func_app_package" {
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  name      = "app-package"
  parent_id = "${azurerm_storage_account.func.id}/blobServices/default"
  body = {
    properties = {
      publicAccess = "None"
    }
  }
}
