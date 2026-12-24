# ─────────────────────────────────────────────────────────────────────────────
# Microsoft Sentinel — SIEM over the Log Analytics workspace.
#
# Onboarding enables the Sentinel (SecurityInsights) solution on the workspace so
# the NSP access logs + FunctionAppLogs already flowing into the LAW become
# available to Sentinel analytics. Data connectors / analytics rules are out of
# scope for the POC.
# ─────────────────────────────────────────────────────────────────────────────

resource "azurerm_sentinel_log_analytics_workspace_onboarding" "poc" {
  count = var.enable_sentinel ? 1 : 0

  workspace_id                 = azurerm_log_analytics_workspace.poc.id
  customer_managed_key_enabled = false
}
