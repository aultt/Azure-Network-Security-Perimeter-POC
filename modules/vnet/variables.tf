variable "name" {
  description = "VNet name"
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

variable "address_space" {
  description = "VNet address space CIDR blocks"
  type        = list(string)
}

# Azure always returns dhcpOptions, so leaving this null makes every plan propose
# to null it. Pass `{ dns_servers = [] }` for Azure-provided DNS.
variable "dns_servers" {
  description = "Custom DNS servers for the VNet. Pass `{ dns_servers = [] }` to use Azure-provided DNS."
  type = object({
    dns_servers = set(string)
  })
  default = null
}

variable "subnets" {
  description = "Map of subnet definitions."
  type = map(object({
    name = string
    # Exactly one of these; upstream validates. Prefer the singular form for a
    # single CIDR -- Azure returns only that, so the plural spelling makes every
    # plan propose to null it.
    address_prefix    = optional(string)
    address_prefixes  = optional(list(string))
    service_endpoints = optional(set(string))
    nat_gateway = optional(object({
      id = string
    }))
    route_table = optional(object({
      id = string
    }))
    network_security_group = optional(object({
      id = string
    }))
    default_outbound_access_enabled = optional(bool, false)
    delegation = optional(list(object({
      name = string
      service_delegation = object({
        name = string
      })
    })))
  }))
  default = {}
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
