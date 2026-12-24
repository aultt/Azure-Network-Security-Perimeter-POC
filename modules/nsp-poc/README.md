# nsp-poc

The full PoC stack. Called by the root module, which documents and validates the
inputs in [variables.tf](../../variables.tf); every input here is required.

| File | Resources |
|------|-----------|
| `network.tf` | Resource group, VNet with two subnets, NAT gateway |
| `nsp.tf` | Perimeter, profile, access rules, member associations, access logs |
| `storage.tf` | Public perimeter-governed account; private Function account with three endpoints |
| `eventhub.tf` | Namespace without SAS keys, hub, consumer group, private endpoint |
| `keyvault.tf` | Key Vault and the optional storage customer-managed key |
| `function.tf` | Flex Consumption Function App, its identity and role assignments |
| `monitoring.tf` | Log Analytics, Application Insights, Azure Monitor Private Link Scope |
| `dcr.tf` | Optional data collection endpoint and rule |
| `sentinel.tf` | Optional Microsoft Sentinel onboarding |

Outputs are listed in [outputs.tf](outputs.tf).
`application_insights_connection_string` is marked sensitive.
