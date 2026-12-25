using '../operations/migration-vm.bicep'

// Deploy separately for an approved task only. No private key, password, or
// connection string is accepted by this template.
param location = 'centralus'
param vmName = readEnvironmentVariable('SATURDAY_SCOUT_BETA_TEMP_VM_NAME')
param subnetId = readEnvironmentVariable('SATURDAY_SCOUT_BETA_OPERATIONS_SUBNET_ID')
param postgresSubnetPrefix = readEnvironmentVariable('SATURDAY_SCOUT_BETA_POSTGRES_SUBNET_PREFIX')
param keyVaultName = readEnvironmentVariable('SATURDAY_SCOUT_BETA_KEY_VAULT_NAME')
param storageAccountName = readEnvironmentVariable('SATURDAY_SCOUT_BETA_STORAGE_ACCOUNT_NAME')
param operatorSshPublicKey = readEnvironmentVariable('SATURDAY_SCOUT_OPERATOR_SSH_PUBLIC_KEY')
param operatorUserName = 'scoutops'
// Approved estimate: 2 vCPUs, 4 GiB RAM; Azure CLI reported no subscription restrictions in Central US.
param vmSize = 'Standard_B2als_v2'
param enableCfbdSecretAccess = false
param tags = {
  application: 'SaturdayScout'
  organization: 'GBT'
  environment: 'beta'
  managedBy: 'Bicep'
  workload: 'temporary-operator-task'
}
