param location string
param name string
param addressPrefix string
param appSubnetPrefix string
param postgresSubnetPrefix string
param operationsSubnetPrefix string
param tags object

var privateDnsZoneName = 'private.postgres.database.azure.com'
var appSubnetName = 'snet-appservice-integration'
var postgresSubnetName = 'snet-postgres-delegated'
var operationsSubnetName = 'snet-operations'

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: name
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [addressPrefix]
    }
  }
}

resource appSubnet 'Microsoft.Network/virtualNetworks/subnets@2023-09-01' = {
  parent: virtualNetwork
  name: appSubnetName
  properties: {
    addressPrefix: appSubnetPrefix
    delegations: [
      {
        name: 'appservice-delegation'
        properties: {
          serviceName: 'Microsoft.Web/serverFarms'
        }
      }
    ]
    serviceEndpoints: [
      {
        service: 'Microsoft.Storage'
      }
    ]
  }
}

resource postgresSubnet 'Microsoft.Network/virtualNetworks/subnets@2023-09-01' = {
  parent: virtualNetwork
  name: postgresSubnetName
  properties: {
    addressPrefix: postgresSubnetPrefix
    delegations: [
      {
        name: 'postgres-flexible-server-delegation'
        properties: {
          serviceName: 'Microsoft.DBforPostgreSQL/flexibleServers'
        }
      }
    ]
    serviceEndpoints: []
  }
}

resource operationsSubnet 'Microsoft.Network/virtualNetworks/subnets@2023-09-01' = {
  parent: virtualNetwork
  name: operationsSubnetName
  properties: {
    addressPrefix: operationsSubnetPrefix
    // New VNets do not provide implicit outbound connectivity. Add only an explicitly approved egress path.
    defaultOutboundAccess: false
    // Allows the short-lived migration VM to reach only the storage account's
    // service-endpoint-restricted public endpoint for reviewed artifacts.
    serviceEndpoints: [
      {
        service: 'Microsoft.Storage'
      }
    ]
  }
}

resource privateDnsZone 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: privateDnsZoneName
  location: 'global'
  tags: tags
}

resource dnsVnetLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = {
  parent: privateDnsZone
  name: '${name}-link'
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: virtualNetwork.id
    }
  }
}

output virtualNetworkId string = virtualNetwork.id
output appSubnetId string = appSubnet.id
output postgresSubnetId string = postgresSubnet.id
output operationsSubnetId string = operationsSubnet.id
output privateDnsZoneId string = privateDnsZone.id
