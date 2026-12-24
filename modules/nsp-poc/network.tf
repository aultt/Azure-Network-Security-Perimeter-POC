# ─────────────────────────────────────────────────────────────────────────────
# Foundation: resource group + self-contained VNet
#
# The VNet holds everything on the "private" side of the POC:
#   * snet-privatelink — Event Hub + AMPLS private endpoints
#   * snet-functions   — delegated to Microsoft.App/environments for the Flex
#                        Consumption Function App's regional VNet integration
# ─────────────────────────────────────────────────────────────────────────────

data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

resource "azurerm_resource_group" "poc" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# NAT gateway for the Function's regional VNet integration subnet. With
# vnet_route_all_enabled = true, ALL of the Function's outbound egresses through
# snet-functions, which has no default outbound. Private endpoints cover storage,
# Event Hub and Monitor, but Entra ID token requests, the Functions control plane
# and CRL/OCSP checks are public. Without egress the trigger host can't start.
resource "azurerm_public_ip" "nat" {
  name                = "pip-nat-${var.name_prefix}-${var.location}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags

  # Azure auto-populates ip_tags on the public IP; without this the provider
  # tries to remove them on every apply, which forces a replace of the IP (and
  # the NAT association), briefly dropping the Function's egress each apply.
  lifecycle {
    ignore_changes = [ip_tags]
  }
}

resource "azurerm_nat_gateway" "poc" {
  name                = "nat-${var.name_prefix}-${var.location}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  sku_name            = "Standard"
  tags                = var.tags
}

resource "azurerm_nat_gateway_public_ip_association" "poc" {
  nat_gateway_id       = azurerm_nat_gateway.poc.id
  public_ip_address_id = azurerm_public_ip.nat.id
}

module "vnet" {
  source = "../vnet"

  name                = "vnet-${var.name_prefix}-${var.location}"
  location            = var.location
  resource_group_name = azurerm_resource_group.poc.name
  address_space       = var.vnet_address_space
  dns_servers         = { dns_servers = [] } # Azure-provided DNS
  tags                = var.tags

  subnets = {
    privatelink = {
      name           = "snet-privatelink"
      address_prefix = var.privatelink_subnet_prefix
    }
    functions = {
      name           = "snet-functions"
      address_prefix = var.functions_subnet_prefix
      nat_gateway = {
        id = azurerm_nat_gateway.poc.id
      }
      delegation = [{
        name = "flexfunc"
        service_delegation = {
          name = "Microsoft.App/environments"
        }
      }]
    }
  }
}

locals {
  privatelink_subnet_id = module.vnet.subnet_ids["privatelink"]
  functions_subnet_id   = module.vnet.subnet_ids["functions"]
}
