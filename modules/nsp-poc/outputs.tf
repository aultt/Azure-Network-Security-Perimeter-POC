# ─────────────────────────────────────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────────────────────────────────────

output "resource_group_name" {
  description = "Resource group holding the POC."
  value       = azurerm_resource_group.poc.name
}

output "vnet_id" {
  description = "POC VNet resource ID."
  value       = module.vnet.vnet_id
}

output "storage_account_name" {
  description = "Public storage account governed by the NSP."
  value       = azurerm_storage_account.poc.name
}

output "function_storage_account_name" {
  description = "Private storage account backing the Function App (AzureWebJobsStorage), reached only over private endpoints."
  value       = azurerm_storage_account.func.name
}

output "eventhub_namespace" {
  description = "Public Event Hub namespace governed by the NSP."
  value       = azurerm_eventhub_namespace.poc.name
}

output "eventhub_fqdn" {
  description = "Fully-qualified Event Hub namespace host (used by the Function producer/consumer)."
  value       = "${azurerm_eventhub_namespace.poc.name}.servicebus.windows.net"
}

output "eventhub_name" {
  description = "Event hub (entity) name."
  value       = azurerm_eventhub.poc.name
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID."
  value       = azurerm_log_analytics_workspace.poc.id
}

output "ampls_id" {
  description = "Azure Monitor Private Link Scope resource ID."
  value       = azurerm_monitor_private_link_scope.poc.id
}

output "application_insights_connection_string" {
  description = "Application Insights connection string used by the Function."
  value       = azurerm_application_insights.poc.connection_string
  sensitive   = true
}

output "function_app_name" {
  description = "Function App name (deploy sample code here)."
  value       = azurerm_function_app_flex_consumption.poc.name
}

output "function_app_default_hostname" {
  description = "Function App default hostname."
  value       = azurerm_function_app_flex_consumption.poc.default_hostname
}

output "function_principal_id" {
  description = "User-assigned managed identity principal ID used by the Function App."
  value       = azurerm_user_assigned_identity.func.principal_id
}

output "nsp_id" {
  description = "Network Security Perimeter resource ID."
  value       = azapi_resource.nsp.id
}

output "nsp_access_mode" {
  description = "Access mode applied to the NSP resource associations."
  value       = var.nsp_access_mode
}

output "key_vault_id" {
  description = "Key Vault resource ID (null when enable_key_vault = false)."
  value       = one(azurerm_key_vault.poc[*].id)
}

output "key_vault_name" {
  description = "Key Vault name (null when enable_key_vault = false)."
  value       = one(azurerm_key_vault.poc[*].name)
}

output "storage_cmk_key_id" {
  description = "Customer-managed key ID encrypting the public storage account (null when CMK disabled)."
  value       = one(azurerm_key_vault_key.storage_cmk[*].id)
}

output "data_collection_endpoint_id" {
  description = "Data Collection Endpoint resource ID (null when enable_dcr = false)."
  value       = one(azurerm_monitor_data_collection_endpoint.poc[*].id)
}

output "data_collection_rule_id" {
  description = "Data Collection Rule resource ID (null when enable_dcr = false)."
  value       = one(azurerm_monitor_data_collection_rule.poc[*].id)
}

output "sentinel_onboarded" {
  description = "Whether Microsoft Sentinel is onboarded onto the workspace."
  value       = var.enable_sentinel
}
