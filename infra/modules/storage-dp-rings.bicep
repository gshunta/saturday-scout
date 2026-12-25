param location string
param name string
param appSubnetId string
param operationsSubnetId string
param tags object

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: name
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    accessTier: 'Hot'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    publicNetworkAccess: 'Enabled'
    networkAcls: {
      bypass: 'None'
      defaultAction: 'Deny'
      virtualNetworkRules: [
        {
          id: appSubnetId
          action: 'Allow'
        }
        {
          id: operationsSubnetId
          action: 'Allow'
        }
      ]
    }
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
}

resource playerContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'dp-player'
  properties: {
    publicAccess: 'None'
  }
}

resource sharedContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'dp-shared'
  properties: {
    publicAccess: 'None'
  }
}

resource operationsArtifactsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'ops-artifacts'
  properties: {
    publicAccess: 'None'
  }
}

output id string = storage.id
output name string = storage.name
output playerContainerId string = playerContainer.id
output sharedContainerId string = sharedContainer.id
output operationsArtifactsContainerId string = operationsArtifactsContainer.id
output playerBlobUri string = 'https://${storage.name}.blob.${environment().suffixes.storage}/dp-player/keyring.xml'
output sharedBlobUri string = 'https://${storage.name}.blob.${environment().suffixes.storage}/dp-shared/keyring.xml'
