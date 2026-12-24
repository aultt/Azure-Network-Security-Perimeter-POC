# ─────────────────────────────────────────────────────────────────────────────
# Network Security Perimeter (NSP)
#
# NSP has no first-class azurerm resource, so it is driven through azapi against
# Microsoft.Network/networkSecurityPerimeters* (API 2025-05-01 by default).
#
# Topology:
#   networkSecurityPerimeter
#     └── profile ("default")
#           ├── access rule(s)  — who may reach members from OUTSIDE the perimeter
#           └── resourceAssociation(s)
#                 ├── storage account   (accessMode = var.nsp_access_mode)
#                 └── Event Hub namespace(accessMode = var.nsp_access_mode)
#
# accessMode 'Learning' (default) audits without blocking so the end-to-end POC
# keeps working while NSP access logs populate. Flip var.nsp_access_mode to
# 'Enforced' to make the perimeter actively gate public access.
# ─────────────────────────────────────────────────────────────────────────────

resource "azapi_resource" "nsp" {
  type      = "Microsoft.Network/networkSecurityPerimeters@${var.nsp_api_version}"
  name      = "nsp-${var.name_prefix}-${var.location}"
  parent_id = azurerm_resource_group.poc.id
  location  = var.location
  tags      = var.tags

  body = {
    properties = {}
  }

  response_export_values = ["id"]
}

resource "azapi_resource" "nsp_profile" {
  type      = "Microsoft.Network/networkSecurityPerimeters/profiles@${var.nsp_api_version}"
  name      = "default"
  parent_id = azapi_resource.nsp.id

  body = {
    properties = {}
  }

  response_export_values = ["id"]
}

# ── Inbound access rule: allow this subscription to reach perimeter members ───
# Lets resources in the same subscription (identified by subscription id) reach
# the storage account / Event Hub through the public endpoint even when the
# association is Enforced. Without an allow rule, Enforced mode denies all
# external public access.
resource "azapi_resource" "nsp_rule_subscription" {
  type      = "Microsoft.Network/networkSecurityPerimeters/profiles/accessRules@${var.nsp_api_version}"
  name      = "allow-subscription"
  parent_id = azapi_resource.nsp_profile.id

  body = {
    properties = {
      direction = "Inbound"
      subscriptions = [
        { id = data.azurerm_subscription.current.id }
      ]
    }
  }
}

# ── Optional inbound access rule: allow specific public IP CIDRs ──────────────
resource "azapi_resource" "nsp_rule_public_ips" {
  count     = length(var.allowed_public_ips) > 0 ? 1 : 0
  type      = "Microsoft.Network/networkSecurityPerimeters/profiles/accessRules@${var.nsp_api_version}"
  name      = "allow-public-ips"
  parent_id = azapi_resource.nsp_profile.id

  body = {
    properties = {
      direction       = "Inbound"
      addressPrefixes = var.allowed_public_ips
    }
  }
}

# ── Optional outbound access rule: approved egress FQDNs ──────────────────────
# Restricts what perimeter members may reach OUTBOUND to
# an explicit FQDN allowlist. Leave var.allowed_outbound_fqdns empty to skip.
resource "azapi_resource" "nsp_rule_outbound_fqdns" {
  count     = length(var.allowed_outbound_fqdns) > 0 ? 1 : 0
  type      = "Microsoft.Network/networkSecurityPerimeters/profiles/accessRules@${var.nsp_api_version}"
  name      = "allow-outbound-fqdns"
  parent_id = azapi_resource.nsp_profile.id

  body = {
    properties = {
      direction                 = "Outbound"
      fullyQualifiedDomainNames = var.allowed_outbound_fqdns
    }
  }
}

# ── Resource associations: bind the PaaS members into the perimeter ──────────
resource "azapi_resource" "nsp_assoc_storage" {
  type      = "Microsoft.Network/networkSecurityPerimeters/resourceAssociations@${var.nsp_api_version}"
  name      = "assoc-storage"
  parent_id = azapi_resource.nsp.id

  body = {
    properties = {
      accessMode          = var.nsp_access_mode
      privateLinkResource = { id = azurerm_storage_account.poc.id }
      profile             = { id = azapi_resource.nsp_profile.id }
    }
  }

  depends_on = [azapi_resource.nsp_rule_subscription]
}

resource "azapi_resource" "nsp_assoc_eventhub" {
  type      = "Microsoft.Network/networkSecurityPerimeters/resourceAssociations@${var.nsp_api_version}"
  name      = "assoc-eventhub"
  parent_id = azapi_resource.nsp.id

  body = {
    properties = {
      accessMode          = var.nsp_access_mode
      privateLinkResource = { id = azurerm_eventhub_namespace.poc.id }
      profile             = { id = azapi_resource.nsp_profile.id }
    }
  }

  depends_on = [azapi_resource.nsp_rule_subscription]
}

# Key Vault member, inside the perimeter alongside storage + Event Hub. Only created when the vault is enabled.
resource "azapi_resource" "nsp_assoc_keyvault" {
  count     = var.enable_key_vault ? 1 : 0
  type      = "Microsoft.Network/networkSecurityPerimeters/resourceAssociations@${var.nsp_api_version}"
  name      = "assoc-keyvault"
  parent_id = azapi_resource.nsp.id

  body = {
    properties = {
      accessMode          = var.nsp_access_mode
      privateLinkResource = { id = azurerm_key_vault.poc[0].id }
      profile             = { id = azapi_resource.nsp_profile.id }
    }
  }

  depends_on = [azapi_resource.nsp_rule_subscription]
}

# ── NSP access logs → Log Analytics workspace ────────────────────────────────
# Surfaces the perimeter's allow/deny decisions in the workspace so 'Learning'
# mode is actually observable during the POC.
resource "azurerm_monitor_diagnostic_setting" "nsp" {
  name                       = "nsp-to-law"
  target_resource_id         = azapi_resource.nsp.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.poc.id

  enabled_log {
    category_group = "allLogs"
  }
}
