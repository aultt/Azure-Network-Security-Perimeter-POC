# ─────────────────────────────────────────────────────────────────────────────
# Module inputs — mirror the root variables (minus subscription_id + deploy,
# which are handled at the root). Validation/rich docs live in the root
# variables.tf; these are the terse consumer-side declarations.
# ─────────────────────────────────────────────────────────────────────────────

variable "location" {
  type = string
}

variable "data_location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "name_prefix" {
  type = string
}

variable "vnet_address_space" {
  type = list(string)
}

variable "privatelink_subnet_prefix" {
  type = string
}

variable "functions_subnet_prefix" {
  type = string
}

variable "eventhub_name" {
  type = string
}

variable "eventhub_partition_count" {
  type = number
}

variable "ampls_ingestion_access_mode" {
  type = string
}

variable "ampls_query_access_mode" {
  type = string
}

variable "log_retention_days" {
  type = number
}

variable "nsp_api_version" {
  type = string
}

variable "nsp_access_mode" {
  type = string
}

variable "allowed_public_ips" {
  type = list(string)
}

variable "storage_secured_by_perimeter" {
  type = bool
}

variable "allowed_outbound_fqdns" {
  type = list(string)
}

variable "enable_key_vault" {
  type = bool
}

variable "key_vault_sku" {
  type = string
}

variable "enable_storage_cmk" {
  type = bool
}

variable "enable_dcr" {
  type = bool
}

variable "enable_sentinel" {
  type = bool
}

variable "function_plan_sku" {
  type = string
}

variable "assign_eventhub_rbac" {
  type = bool
}

variable "tags" {
  type = map(string)
}
