using '../main.bicep'

// This environment template contains no credential values. The secure password
// is read from the operator's process environment at deployment time.
param location = 'centralus'
param namePrefix = 'gbt-scout'
param environmentName = 'beta'
param tags = {
  application: 'SaturdayScout'
  organization: 'GBT'
  environment: 'beta'
  managedBy: 'Bicep'
  workload: 'private-beta'
}
param vnetAddressPrefix = '10.42.0.0/16'
param appIntegrationSubnetPrefix = '10.42.0.0/26'
param postgresSubnetPrefix = '10.42.1.0/27'
param operationsSubnetPrefix = '10.42.2.0/27'
param postgresAdministratorLogin = readEnvironmentVariable('SATURDAY_SCOUT_POSTGRES_ADMIN_LOGIN')
param postgresAdministratorPassword = readEnvironmentVariable('SATURDAY_SCOUT_POSTGRES_ADMIN_PASSWORD')
param githubOidcSubject = 'repo:gshunta/saturday-scout:environment:azure-beta'
param githubDeploymentIdentityName = 'id-gbt-scout-beta-gha'
