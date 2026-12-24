# private-endpoint

One auto-approved private endpoint, registered in the private DNS zones you pass.

| Input | Required | Notes |
|-------|----------|-------|
| `name`, `location`, `resource_group_name`, `subnet_id` | yes | |
| `target_resource_id` | yes | Resource to connect to |
| `subresource_name` | yes | For example `blob`, `namespace`, `azuremonitor` |
| `private_dns_zone_ids` | yes | |
| `private_ip_address` | no | Static IP; dynamic when null |
| `ip_config_member_name` | no | Needed with a static IP when it differs from the subresource, for example `default` for Key Vault |
| `tags` | no | |

Outputs: `id`, `private_ip_address`.
