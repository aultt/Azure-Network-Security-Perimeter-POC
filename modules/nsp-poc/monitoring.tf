# ─────────────────────────────────────────────────────────────────────────────
# Azure Monitor: Log Analytics workspace (in the DATA region, var.data_location)
# + workspace-based Application Insights, fronted by an Azure Monitor Private
# Link Scope (AMPLS — a global resource) reached through a private endpoint.
#
# The AMPLS private endpoint lives in snet-privatelink in the PRIMARY region
# (var.location) and reaches the workspace CROSS-REGION.
#
# Flow:  Function App logs/telemetry ──► Application Insights (workspace-based)
#        ──► Log Analytics workspace.  With the AMPLS private endpoint + the five
#        privatelink DNS zones linked to the VNet, ingestion/query traffic from
#        inside the VNet resolves to private IPs.
# ─────────────────────────────────────────────────────────────────────────────

resource "azurerm_log_analytics_workspace" "poc" {
  name                = "law-${var.name_prefix}-${var.data_location}"
  location            = var.data_location
  resource_group_name = azurerm_resource_group.poc.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = var.tags
}

resource "azurerm_application_insights" "poc" {
  name                = "appi-${var.name_prefix}-${var.location}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  workspace_id        = azurerm_log_analytics_workspace.poc.id
  application_type    = "web"
  tags                = var.tags
}

# ── Azure Monitor Private Link Scope ─────────────────────────────────────────
resource "azurerm_monitor_private_link_scope" "poc" {
  name                  = "ampls-${var.name_prefix}-${var.location}"
  resource_group_name   = azurerm_resource_group.poc.name
  ingestion_access_mode = var.ampls_ingestion_access_mode
  query_access_mode     = var.ampls_query_access_mode
  tags                  = var.tags
}

resource "azurerm_monitor_private_link_scoped_service" "law" {
  name                = "amplsss-law"
  resource_group_name = azurerm_resource_group.poc.name
  scope_name          = azurerm_monitor_private_link_scope.poc.name
  linked_resource_id  = azurerm_log_analytics_workspace.poc.id
}

resource "azurerm_monitor_private_link_scoped_service" "appinsights" {
  name                = "amplsss-appi"
  resource_group_name = azurerm_resource_group.poc.name
  scope_name          = azurerm_monitor_private_link_scope.poc.name
  linked_resource_id  = azurerm_application_insights.poc.id
}

# ── Private DNS zones for Azure Monitor (all five are required by AMPLS) ──────
locals {
  monitor_private_dns_zones = [
    "privatelink.monitor.azure.com",
    "privatelink.oms.opinsights.azure.com",
    "privatelink.ods.opinsights.azure.com",
    "privatelink.agentsvc.azure-automation.net",
    "privatelink.blob.core.windows.net",
  ]
}

resource "azurerm_private_dns_zone" "monitor" {
  for_each            = toset(local.monitor_private_dns_zones)
  name                = each.value
  resource_group_name = azurerm_resource_group.poc.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "monitor" {
  for_each              = azurerm_private_dns_zone.monitor
  name                  = "link-${replace(each.key, ".", "-")}"
  resource_group_name   = azurerm_resource_group.poc.name
  private_dns_zone_name = each.value.name
  virtual_network_id    = module.vnet.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

# ── AMPLS private endpoint (subresource: azuremonitor) ───────────────────────
module "ampls_private_endpoint" {
  source              = "../private-endpoint"
  name                = "pe-ampls-${var.name_prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  subnet_id           = local.privatelink_subnet_id
  target_resource_id  = azurerm_monitor_private_link_scope.poc.id
  subresource_name    = "azuremonitor"
  private_dns_zone_ids = [
    for z in azurerm_private_dns_zone.monitor : z.id
  ]
  tags = var.tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.monitor]
}
