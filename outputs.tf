# ─────────────────────────────────────────────────────────────────────────────
# Outputs — resolve to null when deploy = false (module count == 0).
# `deployed` reports whether the stack is currently provisioned.
# ─────────────────────────────────────────────────────────────────────────────

output "deployed" {
  description = "Whether the POC stack is currently deployed (mirrors var.deploy)."
  value       = var.deploy
}

output "resource_group_name" {
  description = "Resource group holding the POC (null when not deployed)."
  value       = one(module.poc[*].resource_group_name)
}

output "vnet_id" {
  description = "POC VNet resource ID (null when not deployed)."
  value       = one(module.poc[*].vnet_id)
}

output "storage_account_name" {
  description = "Public storage account governed by the NSP (null when not deployed)."
  value       = one(module.poc[*].storage_account_name)
}

output "function_storage_account_name" {
  description = "Private storage account backing the Function App (null when not deployed)."
  value       = one(module.poc[*].function_storage_account_name)
}

output "eventhub_namespace" {
  description = "Public Event Hub namespace governed by the NSP (null when not deployed)."
  value       = one(module.poc[*].eventhub_namespace)
}

output "eventhub_fqdn" {
  description = "Fully-qualified Event Hub namespace host (null when not deployed)."
  value       = one(module.poc[*].eventhub_fqdn)
}

output "eventhub_name" {
  description = "Event hub (entity) name (null when not deployed)."
  value       = one(module.poc[*].eventhub_name)
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace resource ID (null when not deployed)."
  value       = one(module.poc[*].log_analytics_workspace_id)
}

output "ampls_id" {
  description = "Azure Monitor Private Link Scope resource ID (null when not deployed)."
  value       = one(module.poc[*].ampls_id)
}

output "application_insights_connection_string" {
  description = "Application Insights connection string used by the Function (null when not deployed)."
  value       = one(module.poc[*].application_insights_connection_string)
  sensitive   = true
}

output "function_app_name" {
  description = "Function App name — deploy sample code here (null when not deployed)."
  value       = one(module.poc[*].function_app_name)
}

output "function_app_default_hostname" {
  description = "Function App default hostname (null when not deployed)."
  value       = one(module.poc[*].function_app_default_hostname)
}

output "function_principal_id" {
  description = "User-assigned managed identity principal ID of the Function App (null when not deployed)."
  value       = one(module.poc[*].function_principal_id)
}

output "nsp_id" {
  description = "Network Security Perimeter resource ID (null when not deployed)."
  value       = one(module.poc[*].nsp_id)
}

output "nsp_access_mode" {
  description = "Access mode applied to the NSP resource associations (null when not deployed)."
  value       = one(module.poc[*].nsp_access_mode)
}

output "key_vault_name" {
  description = "Key Vault name governing the storage CMK (null when not deployed / disabled)."
  value       = one(module.poc[*].key_vault_name)
}

output "key_vault_id" {
  description = "Key Vault resource ID (null when not deployed / disabled)."
  value       = one(module.poc[*].key_vault_id)
}

output "data_collection_endpoint_id" {
  description = "Data Collection Endpoint resource ID (null when not deployed / disabled)."
  value       = one(module.poc[*].data_collection_endpoint_id)
}

output "data_collection_rule_id" {
  description = "Data Collection Rule resource ID (null when not deployed / disabled)."
  value       = one(module.poc[*].data_collection_rule_id)
}
