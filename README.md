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

## How it works, and where it stops

1. A caller posts to the Function's public HTTPS endpoint with a function key.
2. The Function sends the events to Event Hub over a **private endpoint**, signed in
   with its managed identity. A second function reads them back the same way.
3. The perimeter decides who may use the **public** endpoints of the storage account,
   Event Hub and Key Vault, and logs each decision to Log Analytics.

| Do not assume | Because |
|---------------|---------|
| Events flowing means the perimeter works | They use a private endpoint, and private endpoint traffic needs no perimeter rule. Test the public endpoints separately |
| The default setup blocks anything new | `Learning` mode only logs. `Enforced` blocks |
| `Enforced` means only listed addresses get in | The `allow-subscription` rule also admits callers from the same Azure subscription |
| A perimeter rule grants access to data | It opens the network path only. The caller still needs a data role |
| Everything here is inside the perimeter | The Function App is not a member. Its public endpoint is protected by a function key |

## What has been tested

| Check | Result |
|-------|--------|
| Send and receive events over the private endpoint | Worked live, July 2026, earlier version |
| Perimeter in `Enforced` mode with all three members | Ran live, July 2026, earlier version. There is no saved result of a blocked public call |
| Application Insights through the private link scope | Failed live, cause not found. Use `FunctionAppLogs` |
| Storage customer-managed key (`enable_storage_cmk = true`) | Never deployed successfully |
| This public copy | Offline validation and mocked tests only |

Details: [what has been tested](DEPLOYMENT.md#what-has-been-tested).

## Before you start

- OpenTofu or Terraform 1.9+, the Azure CLI, and Azure Functions Core Tools v4.
- Permission to create resources **and** role assignments, for example Owner.
- The `Microsoft.App` resource provider registered, among others.
- No Azure Policy that forces storage or Key Vault private, or an exemption from it.

Full list: [prerequisites](DEPLOYMENT.md#prerequisites).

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

## Lessons learned

The ones most likely to cost you time. All of them are in
[DEPLOYMENT.md](DEPLOYMENT.md#lessons-learned).

- **`Enforced` can lock out Terraform.** It reads storage over the public endpoint, so
  when your public IP changes, the next plan fails with a 403.
- **An empty storage key beats the identity settings.** The platform added a connection
  string with an empty `AccountKey=`, and the Event Hub listener never started. Setting
  `AzureWebJobsStorage = ""` fixes it.
- **Scale to zero stopped the consumer.** Keep one `always_ready` instance.
- **Role assignments take time.** With shared keys off, creating a container fails until
  the role has spread, hence the `time_sleep` steps.

## Not covered

Event Hub customer-managed keys (they need the Premium or Dedicated tier) and
splitting the stack across subscriptions.

## License

[MIT](LICENSE)
