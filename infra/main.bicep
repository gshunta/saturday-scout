targetScope = 'resourceGroup'

@description('Central US is the approved deployment region.')
@allowed([
  'centralus'
])
param location string = 'centralus'

@description('Compact GBT/product prefix used in Azure resource names.')
@minLength(3)
@maxLength(10)
param namePrefix string = 'gbt-scout'

@description('Approved beta environment name; additional environments are out of scope.')
@allowed([
  'beta'
])
param environmentName string = 'beta'

param tags object = {
  application: 'SaturdayScout'
  organization: 'GBT'
  environment: environmentName
  managedBy: 'Bicep'
  workload: 'private-beta'
}

@description('VNet address space. Confirm no overlap with any existing connected network before deployment.')
param vnetAddressPrefix string = '10.42.0.0/16'
param appIntegrationSubnetPrefix string = '10.42.0.0/26'
param postgresSubnetPrefix string = '10.42.1.0/27'
param operationsSubnetPrefix string = '10.42.2.0/27'

@description('PostgreSQL Flexible Server administrator login. Bootstrap only; application identities are provisioned separately.')
@minLength(1)
param postgresAdministratorLogin string

@description('Securely supplied PostgreSQL server administrator password. Never place the value in a parameter file or command history.')
@secure()
param postgresAdministratorPassword string

@description('GitHub Actions OIDC subject. The deployment workflow uses the protected azure-beta environment subject.')
param githubOidcSubject string = 'repo:gshunta/saturday-scout:environment:azure-beta'
@description('GitHub Actions deployment identity name; role assignments are bootstrapped separately with minimal scope.')
param githubDeploymentIdentityName string = 'id-gbt-scout-beta-gha'

var suffix = uniqueString(resourceGroup().id)
var compactPrefix = replace(namePrefix, '-', '')
var compactEnvironment = replace(environmentName, '-', '')
var vnetName = 'vnet-${namePrefix}-${environmentName}-cu'
var postgresName = 'psql-${namePrefix}-${environmentName}-cu-${suffix}'
var appServicePlanName = 'asp-${namePrefix}-${environmentName}-linux-b1'
// Storage and Key Vault are limited to 24 characters. Ten deterministic
// suffix characters keep both names at exactly 24 while including GBT/product/env.
var storageAccountName = toLower('st${compactPrefix}${compactEnvironment}${substring(suffix, 0, 10)}')
var keyVaultName = toLower('kv${compactPrefix}${compactEnvironment}${substring(suffix, 0, 10)}')
var logAnalyticsName = 'log-${namePrefix}-${environmentName}-cu'
var appInsightsName = 'appi-${namePrefix}-${environmentName}-cu'
var playerAppName = 'app-${namePrefix}-${environmentName}-player-${suffix}'
var apiAppName = 'app-${namePrefix}-${environmentName}-api-${suffix}'
var adminAppName = 'app-${namePrefix}-${environmentName}-admin-${suffix}'

module network 'modules/network-private.bicep' = {
  name: 'gbt-scout-beta-network-${suffix}'
  params: {
    location: location
    name: vnetName
    addressPrefix: vnetAddressPrefix
    appSubnetPrefix: appIntegrationSubnetPrefix
    postgresSubnetPrefix: postgresSubnetPrefix
    operationsSubnetPrefix: operationsSubnetPrefix
    tags: tags
  }
}

module database 'modules/postgres-flexible-private.bicep' = {
  name: 'gbt-scout-beta-postgres-${suffix}'
  params: {
    location: location
    name: postgresName
    administratorLogin: postgresAdministratorLogin
    administratorPassword: postgresAdministratorPassword
    delegatedSubnetId: network.outputs.postgresSubnetId
    privateDnsZoneId: network.outputs.privateDnsZoneId
    tags: tags
  }
}

module storage 'modules/storage-dp-rings.bicep' = {
  name: 'gbt-scout-beta-storage-${suffix}'
  params: {
    location: location
    name: storageAccountName
    appSubnetId: network.outputs.appSubnetId
    operationsSubnetId: network.outputs.operationsSubnetId
    tags: tags
  }
}

module vault 'modules/key-vault.bicep' = {
  name: 'gbt-scout-beta-keyvault-${suffix}'
  params: {
    location: location
    name: keyVaultName
    tenantId: tenant().tenantId
    tags: tags
  }
}

module plan 'modules/app-service-plan.bicep' = {
  name: 'gbt-scout-beta-app-plan-${suffix}'
  params: {
    location: location
    name: appServicePlanName
    tags: tags
  }
}

module monitoring 'modules/monitoring.bicep' = {
  name: 'gbt-scout-beta-monitoring-${suffix}'
  params: {
    location: location
    workspaceName: logAnalyticsName
    applicationInsightsName: appInsightsName
    tags: tags
  }
}

module postgresDiagnostics 'modules/postgres-diagnostics.bicep' = {
  name: 'gbt-scout-beta-postgres-diag-${suffix}'
  params: {
    serverName: postgresName
    workspaceId: monitoring.outputs.workspaceId
  }
}

module githubIdentity 'modules/github-oidc.bicep' = {
  name: 'gbt-scout-beta-github-oidc-${suffix}'
  params: {
    identityName: githubDeploymentIdentityName
    location: location
    repositorySubject: githubOidcSubject
    tags: tags
  }
}

output resourceNames object = {
  virtualNetwork: vnetName
  postgresServer: postgresName
  appServicePlan: appServicePlanName
  storageAccount: storageAccountName
  keyVault: keyVaultName
  logAnalyticsWorkspace: logAnalyticsName
  applicationInsights: appInsightsName
  playerApp: playerAppName
  apiApp: apiAppName
  adminApp: adminAppName
  githubDeploymentIdentity: githubDeploymentIdentityName
}
output resourceSuffix string = suffix
output appServicePlanId string = plan.outputs.id
output storageAccountId string = storage.outputs.id
output logAnalyticsWorkspaceId string = monitoring.outputs.workspaceId
output applicationInsightsName string = appInsightsName

output networkResources object = {
  virtualNetworkId: network.outputs.virtualNetworkId
  appIntegrationSubnetId: network.outputs.appSubnetId
  postgresSubnetId: network.outputs.postgresSubnetId
  operationsSubnetId: network.outputs.operationsSubnetId
  privateDnsZoneId: network.outputs.privateDnsZoneId
}

output databaseResources object = {
  serverId: database.outputs.serverId
  fullyQualifiedDomainName: database.outputs.fullyQualifiedDomainName
  databaseName: database.outputs.databaseName
  publicNetworkAccess: 'Disabled'
}

output securityResources object = {
  keyVaultUri: vault.outputs.uri
  playerDataProtectionKeyId: vault.outputs.playerWrappingKeyId
  sharedDataProtectionKeyId: vault.outputs.sharedWrappingKeyId
  playerDataProtectionBlobUri: storage.outputs.playerBlobUri
  sharedDataProtectionBlobUri: storage.outputs.sharedBlobUri
  operationsArtifactsContainerId: storage.outputs.operationsArtifactsContainerId
  githubDeploymentPrincipalId: githubIdentity.outputs.principalId
  githubFederatedCredentialName: githubIdentity.outputs.federatedCredentialName
}

// App Services and their per-identity access assignments are deployed in apps.bicep
// after the Key Vault secret values and PostgreSQL database roles have been securely initialized.
// The temporary VM has its own independent entrypoint under operations/.
