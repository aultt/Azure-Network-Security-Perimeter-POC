# ─────────────────────────────────────────────────────────────────────────────
# Root — the entire POC is wrapped in the ./modules/nsp-poc child module and
# gated by a single flag. Set deploy = false to provision nothing (a clean
# teardown that keeps the workspace + state); deploy = true builds the stack.
# ─────────────────────────────────────────────────────────────────────────────

module "poc" {
  source = "./modules/nsp-poc"
  count  = var.deploy ? 1 : 0

  location            = var.location
  data_location       = var.data_location
  resource_group_name = var.resource_group_name
  name_prefix         = var.name_prefix

  vnet_address_space        = var.vnet_address_space
  privatelink_subnet_prefix = var.privatelink_subnet_prefix
  functions_subnet_prefix   = var.functions_subnet_prefix

  eventhub_name            = var.eventhub_name
  eventhub_partition_count = var.eventhub_partition_count

  ampls_ingestion_access_mode = var.ampls_ingestion_access_mode
  ampls_query_access_mode     = var.ampls_query_access_mode
  log_retention_days          = var.log_retention_days

  nsp_api_version    = var.nsp_api_version
  nsp_access_mode    = var.nsp_access_mode
  allowed_public_ips = var.allowed_public_ips

  storage_secured_by_perimeter = var.storage_secured_by_perimeter

  allowed_outbound_fqdns = var.allowed_outbound_fqdns
  enable_key_vault       = var.enable_key_vault
  key_vault_sku          = var.key_vault_sku
  enable_storage_cmk     = var.enable_storage_cmk
  enable_dcr             = var.enable_dcr
  enable_sentinel        = var.enable_sentinel

  function_plan_sku    = var.function_plan_sku
  assign_eventhub_rbac = var.assign_eventhub_rbac

  tags = var.tags
}
