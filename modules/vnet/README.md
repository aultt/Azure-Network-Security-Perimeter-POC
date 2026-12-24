# vnet

VNet and subnets, wrapping the Azure Verified Module
`Azure/avm-res-network-virtualnetwork/azurerm`. The version is pinned exactly
because the dependency lock file covers providers, not modules. Module telemetry
is off.

| Input | Required | Notes |
|-------|----------|-------|
| `name`, `location`, `resource_group_name`, `address_space` | yes | |
| `subnets` | no | Map of subnets; keys become the keys of `subnet_ids` |
| `dns_servers` | no | Pass `{ dns_servers = [] }` for Azure-provided DNS |
| `tags` | no | |

For a subnet with one CIDR use `address_prefix`. Azure returns only that form, so
`address_prefixes` with one entry shows a change on every plan.

Outputs: `vnet_id`, `subnet_ids`.
