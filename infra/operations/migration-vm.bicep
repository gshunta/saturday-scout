targetScope = 'resourceGroup'

@description('Resource location. The approved beta region is Central US.')
@allowed([
  'centralus'
])
param location string = 'centralus'

@description('Temporary VM name. Delete the VM and NIC after the approved migration/import task.')
param vmName string
param subnetId string
@description('PostgreSQL delegated subnet CIDR from the approved foundation deployment. VM egress to this subnet is limited to TCP 5432.')
param postgresSubnetPrefix string
param keyVaultName string
param storageAccountName string
@description('Operator-provided SSH public key. Password authentication is disabled; inbound SSH remains blocked.')
param operatorSshPublicKey string
param operatorUserName string = 'scoutops'
@description('Approved temporary operations VM size from the reviewed beta pricing estimate.')
param vmSize string = 'Standard_B2als_v2'
@description('Set true only for an explicitly approved CFBD import operation.')
param enableCfbdSecretAccess bool = false
param tags object

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: '${vmName}-nsg'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'DenyAllInbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'AllowAzureRunCommandHttpsOutbound'
        properties: {
          priority: 100
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'AzureCloud'
        }
      }
      {
        name: 'AllowPrivatePostgres'
        properties: {
          priority: 105
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '5432'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: postgresSubnetPrefix
        }
      }
      {
        name: 'AllowKeyVaultHttpsOutbound'
        properties: {
          priority: 110
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'AzureKeyVault'
        }
      }
      {
        name: 'AllowStorageServiceEndpointHttpsOutbound'
        properties: {
          priority: 115
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'Storage'
        }
      }
      {
        name: 'AllowRequiredPublicHttpsOutbound'
        properties: {
          priority: 120
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'Internet'
        }
      }
      {
        name: 'DenyAllOutbound'
        properties: {
          priority: 4096
          direction: 'Outbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource operationsPublicIp 'Microsoft.Network/publicIPAddresses@2023-09-01' = {
  name: '${vmName}-pip'
  location: location
  tags: union(tags, {
    lifecycle: 'temporary-operator-task'
  })
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
    idleTimeoutInMinutes: 4
  }
}

resource networkInterface 'Microsoft.Network/networkInterfaces@2023-09-01' = {
  name: '${vmName}-nic'
  location: location
  tags: tags
  properties: {
    enableAcceleratedNetworking: false
    ipConfigurations: [
      {
        name: 'primary'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: subnetId
          }
          publicIPAddress: {
            id: operationsPublicIp.id
          }
          primary: true
        }
      }
    ]
    networkSecurityGroup: {
      id: networkSecurityGroup.id
    }
  }
}

resource operationsVm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: vmName
  location: location
  tags: union(tags, {
    lifecycle: 'temporary-operator-task'
  })
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: 'ubuntu-24_04-lts'
        sku: 'server'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        deleteOption: 'Delete'
        diskSizeGB: 32
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
      }
    }
    osProfile: {
      computerName: vmName
      adminUsername: operatorUserName
      linuxConfiguration: {
        disablePasswordAuthentication: true
        provisionVMAgent: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${operatorUserName}/.ssh/authorized_keys'
              keyData: operatorSshPublicKey
            }
          ]
        }
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: networkInterface.id
          properties: {
            primary: true
          }
        }
      ]
    }
  }
}

resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: keyVaultName
}
resource migrationConnectionSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = {
  parent: vault
  name: 'saturday-scout-migration-db-connection'
}
resource cfbdSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = {
  parent: vault
  name: 'cfbd-api-key'
}
resource operationsStorage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: storageAccountName
}
resource operationsBlobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: operationsStorage
  name: 'default'
}
resource operationsArtifactsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' existing = {
  parent: operationsBlobService
  name: 'ops-artifacts'
}

var secretsUserRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
var blobDataReaderRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')

resource migrationSecretAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: migrationConnectionSecret
  name: guid(migrationConnectionSecret.id, vmName, secretsUserRole)
  properties: {
    roleDefinitionId: secretsUserRole
    principalId: operationsVm.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource operationsArtifactRead 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: operationsArtifactsContainer
  name: guid(operationsArtifactsContainer.id, vmName, blobDataReaderRole)
  properties: {
    roleDefinitionId: blobDataReaderRole
    principalId: operationsVm.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource cfbdSecretAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enableCfbdSecretAccess) {
  scope: cfbdSecret
  name: guid(cfbdSecret.id, vmName, secretsUserRole)
  properties: {
    roleDefinitionId: secretsUserRole
    principalId: operationsVm.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

output vmId string = operationsVm.id
output vmPrivateIpAddress string = networkInterface.properties.ipConfigurations[0].properties.privateIPAddress
output vmPublicIpAddress string = operationsPublicIp.properties.ipAddress
output vmPrincipalId string = operationsVm.identity.principalId
