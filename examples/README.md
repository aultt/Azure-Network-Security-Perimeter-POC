# Examples

Variable files for the root module. Copy one to a `.tfvars` file (ignored by
Git), edit it, and pass it with `-var-file`.

| File | Shows |
|------|-------|
| `enforced.tfvars.example` | Perimeter in Enforced mode with one allowed public IP |
| `private-monitoring.tfvars.example` | Azure Monitor ingestion and query restricted to the private endpoint |

```sh
cp examples/enforced.tfvars.example enforced.tfvars
tofu plan -var-file=enforced.tfvars
```
