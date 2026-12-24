# Azure Network Security Perimeter PoC

Terraform/OpenTofu example that puts a public storage account, a public Event Hub
namespace and a Key Vault inside an Azure **Network Security Perimeter (NSP)**,
while a VNet-integrated Azure Function produces and consumes events over private
endpoints. Access to storage and Event Hub uses managed identity, not account
keys or SAS keys.

This is a proof of concept, not a production baseline or compliance
certification. All names, IDs and addresses here are examples.

## Architecture

![Network Security Perimeter PoC architecture](architecture.png)

The image is rendered from [architecture.mmd](architecture.mmd):

```sh
npx --yes --package @mermaid-js/mermaid-cli mmdc -i architecture.mmd -o architecture.png -b white -s 2
```

| Region variable | Default | Holds |
|-----------------|---------|-------|
| `location` | `eastus` | VNet, private endpoints, NSP, Key Vault, Function App and its private storage |
| `data_location` | `eastus2` | Public storage account, Event Hub namespace, Log Analytics workspace |

The Event Hub and Azure Monitor private endpoints reach their targets across
regions.

## Layout

| Path | Purpose |
|------|---------|
| `*.tf` | Root module: provider setup, variables, and one gated module call |
| [modules/nsp-poc](modules/nsp-poc/README.md) | The whole stack |
| [modules/vnet](modules/vnet/README.md) | VNet and subnets, wrapping an Azure Verified Module |
| [modules/private-endpoint](modules/private-endpoint/README.md) | Private endpoint with DNS zone group |
| [function-app](function-app/README.md) | Sample Python producer and consumer |
| [examples](examples/README.md) | Variable files for common setups |
| [tests](tests/poc.tftest.hcl) | Offline tests with mocked providers |
| [DEPLOYMENT.md](DEPLOYMENT.md) | Deploy, verify, and lessons learned |

## Validate offline

No Azure credentials needed:

```sh
tofu init -backend=false
tofu fmt -check -recursive
tofu validate
tofu test
```

## Deploy

⚠️ This creates billable resources: Event Hub Standard, five private endpoints, a
NAT gateway, Log Analytics with Sentinel, and one always-ready Function instance.

```sh
az login
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
tofu init
tofu plan
tofu apply
```

`terraform` works in place of `tofu`. Prerequisites, publishing the Function code
and verification are in [DEPLOYMENT.md](DEPLOYMENT.md). State is local by
default and contains sensitive values: configure a protected backend for anything
shared, and never commit it.

Tear down with `tofu destroy`, or `tofu apply -var deploy=false` to remove the
stack and keep the workspace. Key Vault has purge protection, so the deleted vault
stays recoverable for 7 days.

## Design choices

- **Learning mode first.** `nsp_access_mode = "Learning"` logs without blocking.
  Switch to `Enforced` after reading the access logs, and add the public IP you
  run Terraform from to `allowed_public_ips`.
- **`SecuredByPerimeter` storage.** The perimeter is the only authority for public
  access to the public storage account; its own firewall is no longer a fallback.
- **Two storage accounts.** The public one is the perimeter demo. A separate
  private one backs the Function runtime over blob, queue and table endpoints.
- **NSP through `azapi`.** `azurerm` had no perimeter resource when this was written.
- **A NAT gateway as well as private endpoints.** The Function sends all outbound
  traffic through its subnet, which has no default outbound access. Entra ID
  tokens, the Functions control plane and CRL/OCSP checks need public egress.
- **Event Hub is public and private.** The perimeter governs the public endpoint;
  the Function uses the private one.

## Not covered

Event Hub customer-managed keys (they need the Premium or Dedicated tier) and
splitting the stack across subscriptions.

## License

[MIT](LICENSE)
