# ─────────────────────────────────────────────────────────────────────────────
# Key Vault — RBAC-authorized, purge-protected (required for CMK), and governed by the Network Security Perimeter (member, like storage + Event Hub).
#
# It is PUBLIC-endpoint (public_network_access_enabled = true) with a Deny firewall
# that bypasses AzureServices, exactly like the storage + Event Hub design here: the
# NSP is the perimeter/security boundary, and the AzureServices bypass lets the
# Storage encryption service reach the vault to unwrap the customer-managed key
# (CMK). This mirrors the storage account's "public + NSP-governed" posture rather
# than adding a separate private endpoint.
#
# CMK is applied to the PUBLIC NSP-governed storage account only. It is NOT applied
# to the Event Hub namespace: Event Hubs CMK requires the Premium/Dedicated tier and
# this POC runs the Standard SKU (eventhub.tf).
# ─────────────────────────────────────────────────────────────────────────────

resource "azurerm_key_vault" "poc" {
  count = var.enable_key_vault ? 1 : 0

  name                = "kv-${var.name_prefix}-${random_string.storage_suffix.result}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = var.key_vault_sku

  # RBAC (not vault access policies) for data-plane authorization — consistent
  # with the secretless, RBAC-everywhere design of the rest of the POC.
  rbac_authorization_enabled = true

  # purge protection is REQUIRED for a vault that backs storage CMK.
  purge_protection_enabled   = true
  soft_delete_retention_days = 7

  # Public endpoint stays reachable; the NSP governs perimeter access. The Deny
  # firewall + AzureServices bypass keeps the data plane closed to arbitrary
  # public callers while still letting the Storage encryption service unwrap the
  # CMK (the storage account is public, not in the VNet, so it cannot use a PE).
  public_network_access_enabled = true

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  tags = var.tags
}

# The deploying principal needs data-plane crypto rights to create the CMK key
# (RBAC vault — Owner does not grant data-plane access).
resource "azurerm_role_assignment" "tf_kv_crypto_officer" {
  count = var.enable_key_vault ? 1 : 0

  scope                = azurerm_key_vault.poc[0].id
  role_definition_name = "Key Vault Crypto Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# RBAC is eventually consistent — wait before creating the key over AAD.
resource "time_sleep" "wait_kv_rbac" {
  count = var.enable_key_vault ? 1 : 0

  depends_on      = [azurerm_role_assignment.tf_kv_crypto_officer]
  create_duration = "60s"
}

# Customer-managed key that encrypts the public storage account at rest.
resource "azurerm_key_vault_key" "storage_cmk" {
  count = var.enable_key_vault && var.enable_storage_cmk ? 1 : 0

  name         = "cmk-storage"
  key_vault_id = azurerm_key_vault.poc[0].id
  key_type     = "RSA"
  key_size     = 2048

  key_opts = [
    "decrypt",
    "encrypt",
    "sign",
    "unwrapKey",
    "verify",
    "wrapKey",
  ]

  depends_on = [time_sleep.wait_kv_rbac]
}

# Dedicated user-assigned identity for storage CMK. Using a UAMI (rather than the
# storage account's system-assigned identity) makes the crypto role assignment
# plan-safe: the UAMI's principal_id is known after its own apply, so it can be
# referenced before the storage account is updated to attach the identity — a
# system-assigned principal_id is not knowable until the account update applies.
resource "azurerm_user_assigned_identity" "storage_cmk" {
  count = var.enable_key_vault && var.enable_storage_cmk ? 1 : 0

  name                = "id-st-cmk-${var.name_prefix}-${var.data_location}"
  location            = var.data_location
  resource_group_name = azurerm_resource_group.poc.name
  tags                = var.tags
}

# The storage account's user-assigned identity (see storage.tf) needs crypto
# access on the vault to wrap/unwrap the CMK.
resource "azurerm_role_assignment" "storage_kv_crypto_user" {
  count = var.enable_key_vault && var.enable_storage_cmk ? 1 : 0

  scope                = azurerm_key_vault.poc[0].id
  role_definition_name = "Key Vault Crypto Service Encryption User"
  principal_id         = azurerm_user_assigned_identity.storage_cmk[0].principal_id
}

# Let the storage identity's crypto role propagate before enabling CMK.
resource "time_sleep" "wait_storage_kv_rbac" {
  count = var.enable_key_vault && var.enable_storage_cmk ? 1 : 0

  depends_on      = [azurerm_role_assignment.storage_kv_crypto_user]
  create_duration = "60s"
}
