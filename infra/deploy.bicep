targetScope = 'subscription'

@description('Resource group name for the single private-beta environment.')
@minLength(1)
param resourceGroupName string

@description('Exact name of the already-created $50 subscription budget. Confirm it exists before deployment; a same-name Bicep deployment updates that budget.')
@minLength(1)
param budgetName string

@description('First day of the month in YYYY-MM-DD format for the existing Cost Management budget period.')
@minLength(10)
@maxLength(10)
param budgetStartDate string

@description('Last day of the existing Cost Management budget period in YYYY-MM-DD format.')
@minLength(10)
@maxLength(10)
param budgetEndDate string

@description('Recipients for the existing subscription budget notifications.')
@minLength(1)
param budgetAlertEmails array

@description('Central US is the approved deployment region.')
@allowed([
  'centralus'
])
param location string = 'centralus'

@description('Resource tags applied to the beta resource group.')
param tags object = {
  application: 'SaturdayScout'
  organization: 'GBT'
  environment: 'beta'
  managedBy: 'Bicep'
}

resource betaResourceGroup 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module subscriptionBudget 'modules/budget-alert.bicep' = {
  name: 'budget-gbt-scout-beta'
  params: {
    budgetName: budgetName
    budgetStartDate: budgetStartDate
    budgetEndDate: budgetEndDate
    contactEmails: budgetAlertEmails
    amount: 50
  }
}

output resourceGroupId string = betaResourceGroup.id
output resourceGroupName string = betaResourceGroup.name
output subscriptionBudgetId string = subscriptionBudget.outputs.id
