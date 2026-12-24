output "vnet_id" {
  description = "VNet resource ID"
  value       = module.virtual_network.resource_id
}

output "subnet_ids" {
  description = "Map of subnet name to subnet resource ID"
  value       = { for k, v in module.virtual_network.subnets : k => v.resource_id }
}
