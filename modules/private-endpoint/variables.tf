variable "name" {
  description = "Private endpoint name"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name"
  type        = string
}

variable "subnet_id" {
  description = "Subnet resource ID to deploy the private endpoint into"
  type        = string
}

variable "target_resource_id" {
  description = "Resource ID of the target service to connect to"
  type        = string
}

variable "subresource_name" {
  description = "Subresource name for the private service connection (e.g. 'account' for Cognitive Services)"
  type        = string
}

variable "private_dns_zone_ids" {
  description = "List of private DNS zone resource IDs to register the endpoint in"
  type        = list(string)
}

# Pin a static private IP to avoid the data-plane re-binding lag Azure incurs
# when a dynamically-assigned PE IP is recycled from a just-destroyed endpoint.
variable "private_ip_address" {
  description = "Optional static private IP for the endpoint NIC. Null = dynamic."
  type        = string
  default     = null
}

variable "ip_config_member_name" {
  description = "Group member name for the static ip_configuration (e.g. 'default' for Key Vault). Defaults to subresource_name."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
