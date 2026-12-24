# ─────────────────────────────────────────────────────────────────────────────
# Data Collection Endpoint (DCE) + Data Collection Rule (DCR).
#
# The DCE is added to the AMPLS as a scoped service so ingestion via the endpoint
# resolves to the AMPLS private endpoint (privatelink.monitor.azure.com) from
# inside the VNet.
#
# The DCR is bound to the DCE and routed
# to the Log Analytics workspace. In this POC it defines a performance-counter
# data flow; nothing streams to it yet (there is no Azure Monitor Agent / VM),
# so it is a starting point rather than an active pipeline.
# ─────────────────────────────────────────────────────────────────────────────

resource "azurerm_monitor_data_collection_endpoint" "poc" {
  count = var.enable_dcr ? 1 : 0

  name                          = "dce-${var.name_prefix}-${var.data_location}"
  location                      = var.data_location
  resource_group_name           = azurerm_resource_group.poc.name
  kind                          = "Linux"
  public_network_access_enabled = false
  description                   = "Private ingestion endpoint fronted by the AMPLS."
  tags                          = var.tags
}

# Bind the DCE into the AMPLS so its ingestion endpoint resolves privately.
resource "azurerm_monitor_private_link_scoped_service" "dce" {
  count = var.enable_dcr ? 1 : 0

  name                = "amplsss-dce"
  resource_group_name = azurerm_resource_group.poc.name
  scope_name          = azurerm_monitor_private_link_scope.poc.name
  linked_resource_id  = azurerm_monitor_data_collection_endpoint.poc[0].id
}

resource "azurerm_monitor_data_collection_rule" "poc" {
  count = var.enable_dcr ? 1 : 0

  name                        = "dcr-${var.name_prefix}-${var.data_location}"
  location                    = var.data_location
  resource_group_name         = azurerm_resource_group.poc.name
  data_collection_endpoint_id = azurerm_monitor_data_collection_endpoint.poc[0].id
  description                 = "Example collection rule bound to the DCE, routed to the LAW."
  tags                        = var.tags

  destinations {
    log_analytics {
      name                  = "law-dest"
      workspace_resource_id = azurerm_log_analytics_workspace.poc.id
    }
  }

  data_sources {
    performance_counter {
      name                          = "perfCounters"
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60
      counter_specifiers            = ["\\Processor(_Total)\\% Processor Time"]
    }
  }

  data_flow {
    streams      = ["Microsoft-Perf"]
    destinations = ["law-dest"]
  }
}
