# Deployment guide and lessons learned

## Prerequisites

1. OpenTofu 1.9+ or Terraform 1.9+, and the Azure CLI signed in.
2. These resource providers registered: `Microsoft.App`, `Microsoft.EventHub`,
   `Microsoft.Insights`, `Microsoft.KeyVault`, `Microsoft.Network`,
   `Microsoft.OperationalInsights`, `Microsoft.OperationsManagement`,
   `Microsoft.SecurityInsights`, `Microsoft.Storage`, `Microsoft.Web`.
   Flex Consumption VNet integration fails without `Microsoft.App`:
   ```sh
   az provider register --namespace Microsoft.App --wait
   ```
3. Permission to create resources **and** role assignments, for example Owner on
   the subscription. `assign_eventhub_rbac = false` skips only the Event Hub
   roles; the storage and Key Vault roles are always assigned.
4. Azure Functions Core Tools v4, to publish the sample code.

## Azure Policy

Policies with a `modify` effect rewrite resources on every write and can undo
parts of this design:

| If a policy forces | Then |
|--------------------|------|
| Storage `publicNetworkAccess = Disabled` | The public storage half of the PoC cannot work; you need an exemption for the resource group |
| Key Vault `publicNetworkAccess = Disabled` | `enable_storage_cmk = true` fails with `403 ForbiddenByConnection` unless Terraform runs with a private path to the vault |
| Shared keys or SAS off | No effect; this stack already disables both |

An exemption needs rights on the scope where the policy is assigned. Owner on the
subscription is not enough for a management-group assignment.

`enable_storage_cmk` needs the same care without any policy: the vault firewall
denies public callers, and keys are created over the data plane.

## Deploy

```sh
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
tofu init
tofu plan
tofu apply

FUNC=$(tofu output -raw function_app_name)
cd function-app
func azure functionapp publish "$FUNC" --python --build remote
```

## Verify

```sh
RG=$(tofu output -raw resource_group_name)
FUNC=$(tofu output -raw function_app_name)
KEY=$(az functionapp function keys list -g "$RG" -n "$FUNC" \
  --function-name produce --query default -o tsv)
curl -s -X POST "https://$FUNC.azurewebsites.net/api/produce?count=5" \
  -H "x-functions-key: $KEY"
```

1. The call returns `{"sent": 5, ...}`. The first call after an idle period can
   return 500 while the identity and AMQP connection warm up; retry it.
2. The namespace's `OutgoingMessages` metric rises to match `IncomingMessages`.
3. In Log Analytics:
   `FunctionAppLogs | where Message startswith "Consumed event"`.
4. The portal shows storage, Event Hub and Key Vault as perimeter members.

## Lessons learned

### Terraform and providers

1. **NSP API version.** `azapi` validates against an embedded schema, so
   `nsp_api_version` must be one your provider version knows.
2. **Role assignments lag.** With shared keys off, creating a blob container needs
   data-plane RBAC that has already propagated. `time_sleep` gates cover this.
3. **NAT public IP replaced on every apply.** Azure fills in `ip_tags`, and the
   provider then wants to replace the address. `ignore_changes = [ip_tags]` stops it.

### Flex Consumption

4. **Subnet delegation** must be `Microsoft.App/environments`, not
   `Microsoft.Web/serverFarms`.
5. **An empty key beats the identity settings.** With shared keys off, the
   platform injected an `AzureWebJobsStorage` connection string with an empty
   `AccountKey=`. It took precedence over `AzureWebJobsStorage__accountName` and
   the other identity settings, so the host failed its storage check and the Event
   Hub listener never started. Setting `AzureWebJobsStorage = ""` fixes it.
6. **Scale to zero stopped the listener.** `always_ready` for `function:consume`
   keeps one instance running. Set it in Terraform, or the next apply removes it.
7. **No default outbound access** on the integration subnet, hence the NAT gateway.

### Private DNS and monitoring

8. **AMPLS brings a blob DNS zone.** Linking `privatelink.blob.core.windows.net`
   to the VNet makes a storage account that has a private link but no record in
   that zone resolve to NXDOMAIN. The Function's account needs its own endpoint.
9. **Application Insights telemetry did not arrive** through the AMPLS endpoint in
   the original deployment, and the cause was not found. The
   `FunctionAppLogs` diagnostic setting goes through the Azure Monitor backend and
   works, so read logs there.

## What has been tested

An earlier version was deployed end to end in July 2026, with producer and consumer
working. That deployment no longer exists. This public copy changed resource
names, set SAS and anonymous blob access off explicitly, set the VNet's DNS and
subnet prefixes in the form Azure returns, and turned off module telemetry. It has
passed offline validation and mocked tests, **not** a fresh Azure deployment.
`enable_storage_cmk = true` was never deployed successfully.
