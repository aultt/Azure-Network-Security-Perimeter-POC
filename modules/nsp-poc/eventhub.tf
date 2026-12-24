# ─────────────────────────────────────────────────────────────────────────────
# Event Hub — PUBLIC namespace (public_network_access_enabled = true) in the DATA
# region (var.data_location, e.g. East US 2), governed by the Network Security
# Perimeter (see nsp.tf) and ALSO reachable privately from the VNet.
#
# The private endpoint lives in snet-privatelink in the PRIMARY region
# (var.location, e.g. East US) and reaches the namespace CROSS-REGION. The
# Function App produces/consumes over that private endpoint (all outbound is
# forced through the VNet), while the NSP is the security boundary for any
# public access to the namespace.
# ─────────────────────────────────────────────────────────────────────────────

resource "azurerm_eventhub_namespace" "poc" {
  name                = "ehns-${var.name_prefix}-${random_string.storage_suffix.result}"
  location            = var.data_location
  resource_group_name = azurerm_resource_group.poc.name
  sku                 = "Standard"
  capacity            = 1

  # Public by design — the NSP association governs public access. Private
  # endpoint access is a separate path and is unaffected by this flag.
  public_network_access_enabled = true

  # No SAS keys: Entra ID only.
  local_authentication_enabled = false

  tags = var.tags
}

resource "azurerm_eventhub" "poc" {
  name              = var.eventhub_name
  namespace_id      = azurerm_eventhub_namespace.poc.id
  partition_count   = var.eventhub_partition_count
  message_retention = 1
}

resource "azurerm_eventhub_consumer_group" "poc" {
  name                = "poc-consumer"
  namespace_name      = azurerm_eventhub_namespace.poc.name
  eventhub_name       = azurerm_eventhub.poc.name
  resource_group_name = azurerm_resource_group.poc.name
}

# ── Private DNS zone + endpoint (subresource: namespace) ─────────────────────
resource "azurerm_private_dns_zone" "eventhub" {
  name                = "privatelink.servicebus.windows.net"
  resource_group_name = azurerm_resource_group.poc.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "eventhub" {
  name                  = "link-eventhub"
  resource_group_name   = azurerm_resource_group.poc.name
  private_dns_zone_name = azurerm_private_dns_zone.eventhub.name
  virtual_network_id    = module.vnet.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

module "eventhub_private_endpoint" {
  source               = "../private-endpoint"
  name                 = "pe-ehns-${var.name_prefix}"
  location             = var.location
  resource_group_name  = azurerm_resource_group.poc.name
  subnet_id            = local.privatelink_subnet_id
  target_resource_id   = azurerm_eventhub_namespace.poc.id
  subresource_name     = "namespace"
  private_dns_zone_ids = [azurerm_private_dns_zone.eventhub.id]
  tags                 = var.tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.eventhub]
}
