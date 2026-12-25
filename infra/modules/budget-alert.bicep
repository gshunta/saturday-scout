targetScope = 'subscription'

param budgetName string
param budgetStartDate string
param budgetEndDate string
@minLength(1)
param contactEmails array
param amount int = 50

resource monthlyBudget 'Microsoft.Consumption/budgets@2023-11-01' = {
  name: budgetName
  properties: {
    category: 'Cost'
    amount: amount
    timeGrain: 'Monthly'
    timePeriod: {
      startDate: '${budgetStartDate}T00:00:00Z'
      endDate: '${budgetEndDate}T00:00:00Z'
    }
    notifications: {
      actual_GreaterThan_70_Percent: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 70
        contactEmails: contactEmails
        thresholdType: 'Actual'
      }
      actual_GreaterThan_90_Percent: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 90
        contactEmails: contactEmails
        thresholdType: 'Actual'
      }
      actual_GreaterThan_100_Percent: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 100
        contactEmails: contactEmails
        thresholdType: 'Actual'
      }
      forecasted_GreaterThan_100_Percent: {
        enabled: true
        operator: 'GreaterThan'
        threshold: 100
        contactEmails: contactEmails
        thresholdType: 'Forecasted'
      }
    }
  }
}

output id string = monthlyBudget.id
