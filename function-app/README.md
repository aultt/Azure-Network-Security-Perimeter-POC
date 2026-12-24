# Sample Function App

Python v2 programming model.

| Function | Trigger | Purpose |
|----------|---------|---------|
| `produce` | HTTP `POST /api/produce?count=N` | Sends 1 to 100 events to the Event Hub over the private endpoint |
| `consume` | Event Hub | Logs each event |

Both use the user-assigned managed identity; Terraform sets the app settings and
roles. `AZURE_CLIENT_ID` tells `DefaultAzureCredential` which identity to use.
`produce` requires a function key.

`--build remote` is required when publishing, because Flex Consumption builds the
package on the server. Commands are in [DEPLOYMENT.md](../DEPLOYMENT.md#deploy).
