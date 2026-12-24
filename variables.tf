# ─────────────────────────────────────────────────────────────────────────────
# Input variables — NSP POC
# ─────────────────────────────────────────────────────────────────────────────

variable "subscription_id" {
  description = "Target subscription ID. Leave null to use the ARM_SUBSCRIPTION_ID env var / az login default."
  type        = string
  default     = null
}

variable "deploy" {
  description = "Master switch for the whole POC. true = provision the full stack; false = provision nothing (a clean teardown that keeps the workspace + Terraform state). Check the `deployed` output to see the current state."
  type        = bool
  default     = true
}

variable "location" {
  description = "Primary Azure region: VNet + subnets, all private endpoints, NSP, Key Vault, App Insights, the Function App and its private storage account."
  type        = string
  default     = "eastus"
}

variable "data_location" {
  description = "Data-plane region for the public storage account, the Event Hub namespace and the Log Analytics workspace. Their private endpoints (Event Hub PE, AMPLS PE) stay in the primary region (var.location) and reach them cross-region."
  type        = string
  default     = "eastus2"
}

variable "resource_group_name" {
  description = "Resource group that holds every POC resource (created in var.location; it can hold resources from both regions)."
  type        = string
  default     = "rg-nsp-poc"
}

variable "name_prefix" {
  description = "Short prefix used to build resource names: 2-14 lowercase letters and digits, starting with a letter (storage account and Key Vault names are limited to 24 characters)."
  type        = string
  default     = "nsppoc"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,13}$", var.name_prefix))
    error_message = "name_prefix must be 2-14 lowercase letters and digits, starting with a letter."
  }
}

# ── Networking ───────────────────────────────────────────────────────────────
variable "vnet_address_space" {
  description = "Address space for the POC VNet."
  type        = list(string)
  default     = ["10.100.0.0/16"]
}

variable "privatelink_subnet_prefix" {
  description = "Subnet CIDR that hosts the Event Hub + AMPLS private endpoints."
  type        = string
  default     = "10.100.1.0/24"
}

variable "functions_subnet_prefix" {
  description = "Subnet CIDR delegated to the Function App for regional VNet integration."
  type        = string
  default     = "10.100.2.0/24"
}

# ── Event Hub ────────────────────────────────────────────────────────────────
variable "eventhub_name" {
  description = "Name of the event hub (entity) inside the namespace."
  type        = string
  default     = "poc-events"
}

variable "eventhub_partition_count" {
  description = "Partition count for the event hub."
  type        = number
  default     = 2
}

# ── Azure Monitor Private Link Scope (AMPLS) ─────────────────────────────────
variable "ampls_ingestion_access_mode" {
  description = "AMPLS ingestion access mode. 'Open' keeps public ingestion working during the POC; 'PrivateOnly' forces ingestion through the private endpoint only."
  type        = string
  default     = "Open"

  validation {
    condition     = contains(["Open", "PrivateOnly"], var.ampls_ingestion_access_mode)
    error_message = "ampls_ingestion_access_mode must be 'Open' or 'PrivateOnly'."
  }
}

variable "ampls_query_access_mode" {
  description = "AMPLS query access mode. 'Open' keeps portal/API queries working from anywhere; 'PrivateOnly' forces queries through the private endpoint only."
  type        = string
  default     = "Open"

  validation {
    condition     = contains(["Open", "PrivateOnly"], var.ampls_query_access_mode)
    error_message = "ampls_query_access_mode must be 'Open' or 'PrivateOnly'."
  }
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention in days."
  type        = number
  default     = 30
}

# ── Network Security Perimeter (NSP) ─────────────────────────────────────────
variable "nsp_api_version" {
  description = "ARM API version for Microsoft.Network/networkSecurityPerimeters* resources (azapi). Must be a version the installed azapi provider's embedded schema supports (2025-05-01 is the latest such GA version at time of writing)."
  type        = string
  default     = "2025-05-01"
}

variable "nsp_access_mode" {
  description = "Access mode applied to the storage + Event Hub NSP associations. 'Learning' (recommended for a POC) audits without blocking so the end-to-end flow keeps working while NSP access logs populate; flip to 'Enforced' to actively gate public access; 'Audit' is a log-only alias."
  type        = string
  default     = "Learning"

  validation {
    condition     = contains(["Learning", "Enforced", "Audit"], var.nsp_access_mode)
    error_message = "nsp_access_mode must be 'Learning', 'Enforced', or 'Audit'."
  }
}

variable "allowed_outbound_fqdns" {
  description = "Optional list of approved egress FQDNs added as an OUTBOUND NSP access rule. Leave empty to skip."
  type        = list(string)
  default     = []
}

variable "allowed_public_ips" {
  description = "Optional list of public IPv4 CIDRs added as an inbound NSP access rule (for example your own egress IP). Leave empty to skip."
  type        = list(string)
  default     = []
}

variable "storage_secured_by_perimeter" {
  description = "When true (default), set the public storage account's publicNetworkAccess to 'SecuredByPerimeter' so the NSP is the SOLE authority for public access — the account's own firewall (default_action) is no longer a fallback. The account is always an NSP member. Set false to keep publicNetworkAccess = Enabled (account firewall + NSP)."
  type        = bool
  default     = true
}

# ── Key Vault + customer-managed key (data-at-rest) ────────────────────────
variable "enable_key_vault" {
  description = "Create a Key Vault, govern it with the NSP (member), and use it to back a customer-managed key for the public storage account. The vault is public-endpoint with a Deny firewall (AzureServices bypass) so the Storage encryption service can unwrap the CMK — the NSP is the boundary, matching the storage + Event Hub design. NOTE: an organization-level Azure Policy that forces Key Vault private also affects this vault."
  type        = bool
  default     = true
}

variable "key_vault_sku" {
  description = "Key Vault SKU. 'standard' (software-protected keys, FIPS 140-2 Level 1) or 'premium' (HSM-backed keys, FIPS 140-2 Level 2/3 at higher cost)."
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "premium"], var.key_vault_sku)
    error_message = "key_vault_sku must be 'standard' or 'premium'."
  }
}

variable "enable_storage_cmk" {
  description = "Encrypt the public NSP-governed storage account at rest with a customer-managed key from the Key Vault (requires enable_key_vault). Default false: Key Vault keys are created over the data plane, so Terraform needs a network path to the vault. The vault firewall denies public callers and Azure Policy may force the vault private; see DEPLOYMENT.md before enabling. Event Hub CMK is not wired because it needs the Premium or Dedicated tier."
  type        = bool
  default     = false
}

# ── Telemetry collection (DCE + DCR) ───────────────────────────────────
variable "enable_dcr" {
  description = "Create a Data Collection Endpoint (added to the AMPLS for private ingestion) + a Data Collection Rule routed to the Log Analytics workspace."
  type        = bool
  default     = true
}

# ── SIEM (Microsoft Sentinel) ───────────────────────────────────────
variable "enable_sentinel" {
  description = "Onboard Microsoft Sentinel onto the Log Analytics workspace."
  type        = bool
  default     = true
}

# ── Function App ─────────────────────────────────────────────────────────────
variable "function_plan_sku" {
  description = "App Service plan SKU for the Function App. FC1 (Flex Consumption) is serverless, supports regional VNet integration, and does not consume dedicated VM/compute quota (unlike EP1 Elastic Premium)."
  type        = string
  default     = "FC1"
}

variable "assign_eventhub_rbac" {
  description = "Assign the Function's managed identity Event Hubs Data Sender/Receiver roles on the namespace. Requires the deploying principal to hold Microsoft.Authorization/roleAssignments/write. Set false and grant manually if it does not."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default = {
    environment = "poc"
    project     = "nsp-poc"
    managedBy   = "terraform"
  }
}
