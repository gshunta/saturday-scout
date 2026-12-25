using '../deploy.bicep'

param resourceGroupName = 'rg-gbt-saturdayscout-beta'
param location = 'centralus'
// Exact existing subscription budget name confirmed by the operator.
param budgetName = 'budget-gbt-saturday-scout-monthly'
param budgetStartDate = readEnvironmentVariable('SATURDAY_SCOUT_BUDGET_START_DATE')
param budgetEndDate = readEnvironmentVariable('SATURDAY_SCOUT_BUDGET_END_DATE')
param budgetAlertEmails = split(readEnvironmentVariable('SATURDAY_SCOUT_BUDGET_ALERT_EMAILS'), ',')
param tags = {
  application: 'SaturdayScout'
  organization: 'GBT'
  environment: 'beta'
  managedBy: 'Bicep'
}
