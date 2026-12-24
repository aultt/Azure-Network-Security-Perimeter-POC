resource "azurerm_private_endpoint" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "${var.name}-psc"
    is_manual_connection           = false
    private_connection_resource_id = var.target_resource_id
    subresource_names              = [var.subresource_name]
  }

  dynamic "ip_configuration" {
    for_each = var.private_ip_address != null ? [1] : []
    content {
      name               = "${var.name}-ipconfig"
      private_ip_address = var.private_ip_address
      subresource_name   = var.subresource_name
      member_name        = coalesce(var.ip_config_member_name, var.subresource_name)
    }
  }

  private_dns_zone_group {
    name                 = "${var.name}-dns"
    private_dns_zone_ids = var.private_dns_zone_ids
  }
}
