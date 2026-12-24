# ─────────────────────────────────────────────────────────────────────────────
# Azure Function App (Linux, Flex Consumption) — lives in the VNet via regional
# VNet integration on snet-functions and forces ALL outbound through the VNet
# (vnet_route_all_enabled). It produces/consumes Event Hub events over the
# private endpoint and ships telemetry to Application Insights → LAW (AMPLS).
#
# Flex Consumption (FC1) is used instead of Elastic Premium because it is
# serverless, needs no dedicated VM/compute quota and still supports regional
# VNet integration.
#
# Secretless by design (shared-key storage auth is disabled):
#   * A user-assigned managed identity (UAMI) is created first and granted
#     Storage Blob Data Contributor, then attached to the Function. A UAMI —
#     not system-assigned — avoids the create-time deadlock where the deployment
#     storage container must be reachable before a system identity would exist.
#   * The same UAMI holds Event Hubs Data Sender/Receiver for produce/consume.
# ─────────────────────────────────────────────────────────────────────────────

resource "azurerm_user_assigned_identity" "func" {
  name                = "id-func-${var.name_prefix}-${var.location}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  tags                = var.tags
}

# UAMI → blob data access on the PRIVATE Function storage account (deployment
# container + AzureWebJobsStorage runtime).
resource "azurerm_role_assignment" "func_storage_blob" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# UAMI → queue data access. The Functions host uses AzureWebJobsStorage queues
# for some internal features; required when the runtime storage is identity-based
# (shared key is disabled on the account).
resource "azurerm_role_assignment" "func_storage_queue" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Queue Data Contributor"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# UAMI → table data access. The host may use AzureWebJobsStorage table storage;
# granted so the fully-private (blob+queue+table PE) account works end-to-end.
resource "azurerm_role_assignment" "func_storage_table" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Table Data Contributor"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# UAMI → Event Hubs data-plane RBAC (produce/consume).
resource "azurerm_role_assignment" "eventhub_sender" {
  count                = var.assign_eventhub_rbac ? 1 : 0
  scope                = azurerm_eventhub_namespace.poc.id
  role_definition_name = "Azure Event Hubs Data Sender"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

resource "azurerm_role_assignment" "eventhub_receiver" {
  count                = var.assign_eventhub_rbac ? 1 : 0
  scope                = azurerm_eventhub_namespace.poc.id
  role_definition_name = "Azure Event Hubs Data Receiver"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# Let the UAMI's role assignments propagate before the Function uses the UAMI
# to reach its deployment container / Event Hub.
resource "time_sleep" "wait_func_rbac" {
  depends_on = [
    azurerm_role_assignment.func_storage_blob,
    azurerm_role_assignment.func_storage_queue,
    azurerm_role_assignment.func_storage_table,
    azurerm_role_assignment.eventhub_sender,
    azurerm_role_assignment.eventhub_receiver,
  ]
  create_duration = "60s"
}

resource "azurerm_service_plan" "poc" {
  name                = "asp-${var.name_prefix}-${var.location}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  os_type             = "Linux"
  sku_name            = var.function_plan_sku
  tags                = var.tags
}

resource "azurerm_function_app_flex_consumption" "poc" {
  name                = "func-${var.name_prefix}-${random_string.storage_suffix.result}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  service_plan_id     = azurerm_service_plan.poc.id

  # Identity-based deployment storage on the PRIVATE Function storage account
  # (shared key is disabled; reached over the blob private endpoint).
  storage_container_type            = "blobContainer"
  storage_container_endpoint        = "${azurerm_storage_account.func.primary_blob_endpoint}${azapi_resource.func_app_package.name}"
  storage_authentication_type       = "UserAssignedIdentity"
  storage_user_assigned_identity_id = azurerm_user_assigned_identity.func.id

  runtime_name           = "python"
  runtime_version        = "3.11"
  instance_memory_in_mb  = 2048
  maximum_instance_count = 40

  # Keep one instance always ready to run the Event Hub trigger's listener. Flex
  # Consumption scales to zero when idle; without an always-ready instance the
  # event-driven scaler does not reliably wake an instance to host the Event Hub
  # listener, so the consumer never processes events. Pinning function:consume=1
  # guarantees the listener runs continuously.
  always_ready {
    name           = "function:consume"
    instance_count = 1
  }

  # Regional VNet integration — outbound egresses through snet-functions.
  virtual_network_subnet_id = local.functions_subnet_id

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.func.id]
  }

  site_config {
    # Force all outbound (Event Hub + Monitor) through the VNet so the private
    # endpoints + private DNS zones are used.
    vnet_route_all_enabled = true

    application_insights_connection_string = azurerm_application_insights.poc.connection_string
  }

  app_settings = {
    # Identity-based runtime storage (AzureWebJobsStorage). The Flex platform
    # would otherwise inject a shared-key connection string, which is dead
    # because shared key is disabled on the account — leaving the host unhealthy.
    #
    # AzureWebJobsStorage is pinned to "" so we OWN the key: otherwise the
    # platform re-injects a connection string with an empty AccountKey= (it can't
    # read a key — shared key is disabled), and that plain value takes precedence
    # over the __-suffixed identity settings, causing the host's storage health
    # check to fail with AuthenticationFailed and the Event Hub listener to never
    # start. Setting it empty makes the host ignore it and use the identity config.
    AzureWebJobsStorage              = ""
    AzureWebJobsStorage__accountName = azurerm_storage_account.func.name
    AzureWebJobsStorage__credential  = "managedidentity"
    AzureWebJobsStorage__clientId    = azurerm_user_assigned_identity.func.client_id

    # Producer settings (DefaultAzureCredential resolves the UAMI via AZURE_CLIENT_ID).
    EVENTHUB_FULLY_QUALIFIED_NAMESPACE = "${azurerm_eventhub_namespace.poc.name}.servicebus.windows.net"
    EVENTHUB_NAME                      = azurerm_eventhub.poc.name
    EVENTHUB_CONSUMER_GROUP            = azurerm_eventhub_consumer_group.poc.name
    AZURE_CLIENT_ID                    = azurerm_user_assigned_identity.func.client_id

    # Identity-based Event Hub trigger connection ("EventHubConnection__*").
    EventHubConnection__fullyQualifiedNamespace = "${azurerm_eventhub_namespace.poc.name}.servicebus.windows.net"
    EventHubConnection__credential              = "managedidentity"
    EventHubConnection__clientId                = azurerm_user_assigned_identity.func.client_id
  }

  tags = var.tags

  depends_on = [
    time_sleep.wait_func_rbac,
    azapi_resource.func_app_package,
    module.func_storage_blob_pe,
    module.func_storage_queue_pe,
    module.func_storage_table_pe,
  ]
}

# Route the Function's host + invocation logs (FunctionAppLogs) to the Log
# Analytics workspace. This is the working observability path: App Insights
# telemetry does not land because the AMPLS private ingestion endpoint isn't
# reachable from the VNet-routed worker, so FunctionAppLogs → LAW (via the Azure
# Monitor backend pipeline, independent of the Function's egress) is how host
# errors like the Event Hub listener startup failure are actually surfaced.
resource "azurerm_monitor_diagnostic_setting" "function" {
  name                       = "func-to-law"
  target_resource_id         = azurerm_function_app_flex_consumption.poc.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.poc.id

  enabled_log {
    category = "FunctionAppLogs"
  }
}
