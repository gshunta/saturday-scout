targetScope = 'resourceGroup'

param location string = 'centralus'
param namePrefix string = 'gbt-scout'
@allowed([
  'beta'
])
param environmentName string = 'beta'
param resourceSuffix string
param tags object
@description('Keep false for first deployment until system identities and Key Vault references have been verified; set true in a later update.')
param appsEnabled bool = false

@description('IDs and names exported from a successful foundation deployment.')
param planId string
param integrationSubnetId string
param storageAccountName string
param keyVaultName string
param applicationInsightsName string
param logAnalyticsWorkspaceId string
param playerBlobUri string
param sharedBlobUri string
param playerWrappingKeyName string = 'dp-player'
param sharedWrappingKeyName string = 'dp-admin-api'
param runtimeDatabaseSecretUri string
@description('Version-pinned secret URI. Player only.')
param playerSigningKeySecretUri string

param playerAllowedHosts string
param apiAllowedHosts string
param adminAllowedHosts string
param playerPublicOrigin string
param apiOrigin string
param adminPublicOrigin string

param apiAssertionPublicKeyPem string
param apiAssertionKeyId string
param apiAssertionIssuer string = 'SaturdayScout.Player'
param apiAssertionAudience string = 'SaturdayScout.Api'
param apiAssertionClientId string = 'saturday-scout-player'
param apiAssertionMaximumLifetimeSeconds int = 180
param playerAssertionLifetimeSeconds int = 120

@description('SCM/Kudu access rules. Empty by default, leaving SCM denied; establish a supported OIDC deployment path before deployment.')
param scmIpRestrictions array = []
@description('Application settings dictionary for trusted proxy forwarding. Default is disabled; only populate proxy entries after ingress validation.')
param trustedProxySettings object = {
  TrustedReverseProxy__Enabled: 'false'
  TrustedReverseProxy__ForwardLimit: '1'
}

var playerName = 'app-${namePrefix}-${environmentName}-player-${resourceSuffix}'
var apiName = 'app-${namePrefix}-${environmentName}-api-${resourceSuffix}'
var adminName = 'app-${namePrefix}-${environmentName}-admin-${resourceSuffix}'
var playerDpApplicationName = 'SaturdayScout.Player.v1'
var sharedDpApplicationName = 'SaturdayScout.SharedIdentity.v1'
var playerDpKeyId = 'https://${keyVaultName}.${environment().suffixes.keyvaultDns}/keys/${playerWrappingKeyName}'
var sharedDpKeyId = 'https://${keyVaultName}.${environment().suffixes.keyvaultDns}/keys/${sharedWrappingKeyName}'
resource applicationInsights 'Microsoft.Insights/components@2020-02-02' existing = {
  name: applicationInsightsName
}
var applicationInsightsConnectionString = applicationInsights.properties.ConnectionString
var commonSettings = union(trustedProxySettings, {
  ASPNETCORE_ENVIRONMENT: 'Production'
  SATURDAY_SCOUT_DB_CONNECTION: '@Microsoft.KeyVault(SecretUri=${runtimeDatabaseSecretUri})'
  Health__DatabaseTimeoutSeconds: '3'
  APPLICATIONINSIGHTS_CONNECTION_STRING: applicationInsightsConnectionString
})
var playerSettings = union(commonSettings, {
  SATURDAY_SCOUT_DP_PROVIDER: 'AzureBlob'
  SATURDAY_SCOUT_DP_KEY_BLOB_URI: playerBlobUri
  SATURDAY_SCOUT_DP_KEY_VAULT_KEY_ID: playerDpKeyId
  SATURDAY_SCOUT_DP_APPLICATION_NAME: playerDpApplicationName
  Player__PublicOrigin: playerPublicOrigin
  Player__ApiOrigin: apiOrigin
  ApiAssertion__Issuer: apiAssertionIssuer
  ApiAssertion__Audience: apiAssertionAudience
  ApiAssertion__ClientId: apiAssertionClientId
  ApiAssertion__KeyId: apiAssertionKeyId
  ApiAssertion__TokenLifetimeSeconds: string(playerAssertionLifetimeSeconds)
  ApiAssertion__PrivateKeyPem: '@Microsoft.KeyVault(SecretUri=${playerSigningKeySecretUri})'
})
var apiSettings = union(commonSettings, {
  SATURDAY_SCOUT_DP_PROVIDER: 'AzureBlob'
  SATURDAY_SCOUT_DP_KEY_BLOB_URI: sharedBlobUri
  SATURDAY_SCOUT_DP_KEY_VAULT_KEY_ID: sharedDpKeyId
  SATURDAY_SCOUT_DP_APPLICATION_NAME: sharedDpApplicationName
  PlayerAssertions__Issuer: apiAssertionIssuer
  PlayerAssertions__Audience: apiAssertionAudience
  PlayerAssertions__AuthorizedClientId: apiAssertionClientId
  PlayerAssertions__MaximumLifetimeSeconds: string(apiAssertionMaximumLifetimeSeconds)
  PlayerAssertions__PublicKeys__0__KeyId: apiAssertionKeyId
  PlayerAssertions__PublicKeys__0__PublicKeyPem: apiAssertionPublicKeyPem
})
var adminSettings = union(commonSettings, {
  SATURDAY_SCOUT_DP_PROVIDER: 'AzureBlob'
  SATURDAY_SCOUT_DP_KEY_BLOB_URI: sharedBlobUri
  SATURDAY_SCOUT_DP_KEY_VAULT_KEY_ID: sharedDpKeyId
  SATURDAY_SCOUT_DP_APPLICATION_NAME: sharedDpApplicationName
  SATURDAY_SCOUT_PUBLIC_ORIGIN: adminPublicOrigin
})

module player 'modules/web-app.bicep' = {
  name: 'gbt-scout-beta-player-app-${resourceSuffix}'
  params: {
    location: location
    name: playerName
    planId: planId
    integrationSubnetId: integrationSubnetId
    enabled: appsEnabled
    allowedHosts: playerAllowedHosts
    appSettings: playerSettings
    scmIpRestrictions: scmIpRestrictions
    tags: tags
  }
}

module api 'modules/web-app.bicep' = {
  name: 'gbt-scout-beta-api-app-${resourceSuffix}'
  params: {
    location: location
    name: apiName
    planId: planId
    integrationSubnetId: integrationSubnetId
    enabled: appsEnabled
    allowedHosts: apiAllowedHosts
    appSettings: apiSettings
    scmIpRestrictions: scmIpRestrictions
    tags: tags
  }
}

module admin 'modules/web-app.bicep' = {
  name: 'gbt-scout-beta-admin-app-${resourceSuffix}'
  params: {
    location: location
    name: adminName
    planId: planId
    integrationSubnetId: integrationSubnetId
    enabled: appsEnabled
    allowedHosts: adminAllowedHosts
    appSettings: adminSettings
    scmIpRestrictions: scmIpRestrictions
    tags: tags
  }
}

module playerDiagnostics 'modules/app-diagnostics.bicep' = {
  name: 'gbt-scout-beta-player-diag-${resourceSuffix}'
  params: {
    appName: playerName
    workspaceId: logAnalyticsWorkspaceId
  }
}
module apiDiagnostics 'modules/app-diagnostics.bicep' = {
  name: 'gbt-scout-beta-api-diag-${resourceSuffix}'
  params: {
    appName: apiName
    workspaceId: logAnalyticsWorkspaceId
  }
}
module adminDiagnostics 'modules/app-diagnostics.bicep' = {
  name: 'gbt-scout-beta-admin-diag-${resourceSuffix}'
  params: {
    appName: adminName
    workspaceId: logAnalyticsWorkspaceId
  }
}

// Existing resource declarations allow role grants at individual container, key, and secret scopes.
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: storageAccountName
}
resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}
resource playerContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' existing = {
  parent: blobService
  name: 'dp-player'
}
resource sharedContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' existing = {
  parent: blobService
  name: 'dp-shared'
}
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: keyVaultName
}
resource runtimeDbSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = {
  parent: vault
  name: 'saturday-scout-runtime-db-connection'
}
resource playerSigningSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = {
  parent: vault
  name: 'saturday-scout-player-api-rsa'
}
resource playerWrappingKey 'Microsoft.KeyVault/vaults/keys@2023-07-01' existing = {
  parent: vault
  name: playerWrappingKeyName
}
resource sharedWrappingKey 'Microsoft.KeyVault/vaults/keys@2023-07-01' existing = {
  parent: vault
  name: sharedWrappingKeyName
}

var storageBlobDataContributorRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
var keyVaultCryptoUserRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'e147488a-f6f5-4113-8e2d-b22465e65bf6')
var keyVaultSecretsUserRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')

resource playerBlobAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: playerContainer
  name: guid(playerContainer.id, playerName, storageBlobDataContributorRole)
  properties: {
    roleDefinitionId: storageBlobDataContributorRole
    principalId: player.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}
resource sharedBlobAccessApi 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: sharedContainer
  name: guid(sharedContainer.id, apiName, storageBlobDataContributorRole)
  properties: {
    roleDefinitionId: storageBlobDataContributorRole
    principalId: api.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}
resource sharedBlobAccessAdmin 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: sharedContainer
  name: guid(sharedContainer.id, adminName, storageBlobDataContributorRole)
  properties: {
    roleDefinitionId: storageBlobDataContributorRole
    principalId: admin.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}

resource playerKeyAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: playerWrappingKey
  name: guid(playerWrappingKey.id, playerName, keyVaultCryptoUserRole)
  properties: {
    roleDefinitionId: keyVaultCryptoUserRole
    principalId: player.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}
resource sharedKeyAccessApi 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: sharedWrappingKey
  name: guid(sharedWrappingKey.id, apiName, keyVaultCryptoUserRole)
  properties: {
    roleDefinitionId: keyVaultCryptoUserRole
    principalId: api.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}
resource sharedKeyAccessAdmin 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: sharedWrappingKey
  name: guid(sharedWrappingKey.id, adminName, keyVaultCryptoUserRole)
  properties: {
    roleDefinitionId: keyVaultCryptoUserRole
    principalId: admin.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}

resource playerSigningSecretAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: playerSigningSecret
  name: guid(playerSigningSecret.id, playerName, keyVaultSecretsUserRole)
  properties: {
    roleDefinitionId: keyVaultSecretsUserRole
    principalId: player.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}
resource playerRuntimeDbSecretAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: runtimeDbSecret
  name: guid(runtimeDbSecret.id, playerName, keyVaultSecretsUserRole)
  properties: {
    roleDefinitionId: keyVaultSecretsUserRole
    principalId: player.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}
resource apiRuntimeDbSecretAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: runtimeDbSecret
  name: guid(runtimeDbSecret.id, apiName, keyVaultSecretsUserRole)
  properties: {
    roleDefinitionId: keyVaultSecretsUserRole
    principalId: api.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}
resource adminRuntimeDbSecretAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: runtimeDbSecret
  name: guid(runtimeDbSecret.id, adminName, keyVaultSecretsUserRole)
  properties: {
    roleDefinitionId: keyVaultSecretsUserRole
    principalId: admin.outputs.principalId
    principalType: 'ServicePrincipal'
  }
}

output playerAppName string = player.outputs.name
output apiAppName string = api.outputs.name
output adminAppName string = admin.outputs.name
output playerPrincipalId string = player.outputs.principalId
output apiPrincipalId string = api.outputs.principalId
output adminPrincipalId string = admin.outputs.principalId
