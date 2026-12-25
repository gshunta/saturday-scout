using '../apps.bicep'

// Populate nonsecret values from the reviewed foundation deployment outputs and
// environment-specific host/configuration inventory. This file deliberately
// keeps sites disabled until identity and secret-reference resolution is checked.
param location = 'centralus'
param namePrefix = 'gbt-scout'
param environmentName = 'beta'
param resourceSuffix = readEnvironmentVariable('SATURDAY_SCOUT_BETA_RESOURCE_SUFFIX')
param tags = {
  application: 'SaturdayScout'
  organization: 'GBT'
  environment: 'beta'
  managedBy: 'Bicep'
  workload: 'private-beta'
}
param appsEnabled = false
param planId = readEnvironmentVariable('SATURDAY_SCOUT_BETA_APP_SERVICE_PLAN_ID')
param integrationSubnetId = readEnvironmentVariable('SATURDAY_SCOUT_BETA_APP_SUBNET_ID')
param storageAccountName = readEnvironmentVariable('SATURDAY_SCOUT_BETA_STORAGE_ACCOUNT_NAME')
param keyVaultName = readEnvironmentVariable('SATURDAY_SCOUT_BETA_KEY_VAULT_NAME')
param applicationInsightsName = readEnvironmentVariable('SATURDAY_SCOUT_BETA_APP_INSIGHTS_NAME')
param logAnalyticsWorkspaceId = readEnvironmentVariable('SATURDAY_SCOUT_BETA_LOG_ANALYTICS_WORKSPACE_ID')
param playerBlobUri = readEnvironmentVariable('SATURDAY_SCOUT_BETA_PLAYER_DP_BLOB_URI')
param sharedBlobUri = readEnvironmentVariable('SATURDAY_SCOUT_BETA_SHARED_DP_BLOB_URI')
param runtimeDatabaseSecretUri = readEnvironmentVariable('SATURDAY_SCOUT_BETA_RUNTIME_DB_SECRET_URI')
param playerSigningKeySecretUri = readEnvironmentVariable('SATURDAY_SCOUT_BETA_PLAYER_SIGNING_SECRET_VERSION_URI')
param playerAllowedHosts = readEnvironmentVariable('SATURDAY_SCOUT_BETA_PLAYER_ALLOWED_HOSTS')
param apiAllowedHosts = readEnvironmentVariable('SATURDAY_SCOUT_BETA_API_ALLOWED_HOSTS')
param adminAllowedHosts = readEnvironmentVariable('SATURDAY_SCOUT_BETA_ADMIN_ALLOWED_HOSTS')
param playerPublicOrigin = readEnvironmentVariable('SATURDAY_SCOUT_BETA_PLAYER_PUBLIC_ORIGIN')
param apiOrigin = readEnvironmentVariable('SATURDAY_SCOUT_BETA_API_ORIGIN')
param adminPublicOrigin = readEnvironmentVariable('SATURDAY_SCOUT_BETA_ADMIN_PUBLIC_ORIGIN')
param apiAssertionPublicKeyPem = readEnvironmentVariable('SATURDAY_SCOUT_API_ASSERTION_PUBLIC_KEY_PEM')
param apiAssertionKeyId = readEnvironmentVariable('SATURDAY_SCOUT_API_ASSERTION_KEY_ID')
param trustedProxySettings = {
  TrustedReverseProxy__Enabled: 'false'
  TrustedReverseProxy__ForwardLimit: '1'
}
