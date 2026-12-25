# Saturday Scout Azure Beta Resource Naming

## Approved naming inputs

| Input | Value |
|---|---|
| Organization | `gbt` |
| Product | `scout` (resource-group display uses `saturdayscout`) |
| Environment | `beta` |
| Region abbreviation | `cu` (Central US) |
| Compact prefix | `gbt-scout` |
| Resource group | `rg-gbt-saturdayscout-beta` |

Azure resource names are case-insensitive where the provider treats them as such. The templates use lowercase names and deterministic suffixes where names need global uniqueness. Existing database, subnet, container, secret, wrapping-key, and service-required child names are intentionally preserved.

## Resource inventory

Names marked **derived** are calculated by Bicep and must be read from the foundation deployment output or a no-change `what-if`; do not guess or manually substitute the suffix.

| Resource | Scope / Bicep location | Name or pattern | Naming notes |
|---|---|---|---|
| Resource group | Subscription / `infra/deploy.bicep` | `rg-gbt-saturdayscout-beta` | Fixed approved name; Central US. |
| Monthly subscription budget | Subscription / `infra/deploy.bicep` | `budget-gbt-saturday-scout-monthly` | Operator-confirmed exact existing name; same-name deployment manages the existing budget. Never create a second budget. |
| VNet | Resource group / `infra/main.bicep` | `vnet-gbt-scout-beta-cu` | Region suffix `cu`. |
| PostgreSQL Flexible Server | Resource group | `psql-gbt-scout-beta-cu-{suffix}` | `{suffix}` is `uniqueString(resourceGroup().id)`, 13 lowercase alphanumeric characters. Globally unique provider name. |
| App Service Plan | Resource group | `asp-gbt-scout-beta-linux-b1` | One shared Linux B1 plan. |
| Player App Service | Resource group / `infra/apps.bicep` | `app-gbt-scout-beta-player-{suffix}` | Global `azurewebsites.net` name; suffix matches foundation output. |
| API App Service | Resource group | `app-gbt-scout-beta-api-{suffix}` | Same suffix. |
| Admin App Service | Resource group | `app-gbt-scout-beta-admin-{suffix}` | Same suffix. |
| Storage account | Resource group | `stgbtscoutbeta{suffix10}` | `suffix10` is the first 10 characters of the deterministic suffix; 24 lowercase alphanumeric characters. |
| Key Vault | Resource group | `kvgbtscoutbeta{suffix10}` | Same suffix10; 24 characters and globally unique. |
| Log Analytics workspace | Resource group | `log-gbt-scout-beta-cu` | Regional abbreviation included. |
| Application Insights | Resource group | `appi-gbt-scout-beta-cu` | Workspace-based. |
| GitHub deployment user-assigned identity | Resource group | `id-gbt-scout-beta-gha` | Federated GitHub Actions identity. |
| Temporary migration/import VM | Separate resource-group deployment | Operator-supplied `SATURDAY_SCOUT_BETA_TEMP_VM_NAME` | Approved size `Standard_B2als_v2` (2 vCPUs/4 GiB), about 10 hours/month; must be unique in the RG and consistent with Azure VM name restrictions. Do not deploy through normal foundation/application steps. |
| Temporary VM public IP | Temporary deployment | `{vmName}-pip` | Standard static IPv4; delete after task. |
| Temporary VM NIC | Temporary deployment | `{vmName}-nic` | Delete after task. |
| Temporary VM NSG | Temporary deployment | `{vmName}-nsg` | Deny all inbound; delete after task. |
| Temporary VM OS disk | Compute-generated | Azure-generated from VM name | Inspect and delete with temporary VM. |

### Preserved child-resource and application names

| Purpose | Existing name |
|---|---|
| App Service integration subnet | `snet-appservice-integration` |
| PostgreSQL delegated subnet | `snet-postgres-delegated` |
| Operations subnet | `snet-operations` |
| Private DNS zone | `private.postgres.database.azure.com` |
| DNS VNet link | `{vnetName}-link` |
| Subnet delegations | `appservice-delegation`; `postgres-flexible-server-delegation` |
| Player Data Protection container | `dp-player` |
| Admin/API Data Protection container | `dp-shared` |
| Temporary operations artifact container | `ops-artifacts` |
| Player wrapping key | `dp-player` |
| Admin/API wrapping key | `dp-admin-api` |
| Runtime DB secret | `saturday-scout-runtime-db-connection` |
| Migration DB secret | Existing migration secret name in the operations module/runbook; preserve it |
| Player API RSA secret | `saturday-scout-player-api-rsa` |
| PostgreSQL database | `saturday_scout` (retain pending provider validation) |
| PostgreSQL TLS configuration | `require_secure_transport` |
| GitHub federated identity credential | `github-main` |
| App Service VNet integration child | `virtualNetwork` |
| App Service basic publishing policies | `scm`; `ftp` |
| Storage Blob service | `default` |
| Budget module deployment | `budget-gbt-scout-beta` (ARM deployment operation name; distinct from budget resource name) |
| Diagnostic settings | `gbt-scout-minimal` |
| Temporary VM network security rules | `DenyAllInbound`, `AllowAzureRunCommandHttpsOutbound`, `AllowPrivatePostgres`, `AllowKeyVaultHttpsOutbound`, `AllowStorageServiceEndpointHttpsOutbound`, `AllowRequiredPublicHttpsOutbound`, `DenyAllOutbound` |
| Temporary VM IP configuration | `primary` |

System-assigned identities do not have operator-selected resource names. Bicep role-assignment names are deterministic GUIDs derived from the target scope, principal, and role; preserve those IDs if creating assignments outside Bicep. Role-assignment IDs are not human-facing names. This includes container-scoped Blob roles, key-scoped Key Vault crypto roles, secret-scoped secret-reader roles, migration VM secret/Blob roles, and GitHub OIDC deployment roles where configured.

## Naming restrictions and deterministic calculation

- Resource group: `rg-gbt-saturdayscout-beta` complies with Azure's resource-group length and character rules.
- Storage account and Key Vault names are 24 characters, satisfying their 24-character maximum. Storage is lowercase alphanumeric; Key Vault is lowercase alphanumeric without separators.
- App Service names use lowercase letters, digits, and hyphens. App Service global uniqueness is provided by the 13-character suffix.
- PostgreSQL server name uses lowercase letters, digits, and hyphens, with the suffix providing global uniqueness.
- Names are deterministic for a given resource group ID: `uniqueString(resourceGroup().id)`. The suffix is not a random per-deployment value and does not change when the same template is redeployed to the same RG.

To see exact names **before creating any foundation resources**, first confirm the RG exists and is the approved RG. Then run the foundation `what-if` with the reviewed parameter file and secure values supplied through the approved process environment. `what-if` does not create resources; inspect the generated resource names and IDs. Alternatively, read `resourceNames` and `resourceSuffix` from a prior successful foundation deployment's outputs. Do not put passwords or PEM material into command-line arguments or parameter files. Do not use the result to create manually named substitutes.

The resource group itself is created by `infra/deploy.bicep` at subscription scope. `infra/main.bicep`, `infra/apps.bicep`, and `infra/operations/migration-vm.bicep` are resource-group-scope entry points and require that RG to exist.

## Manual provisioning and later Bicep adoption

Bicep remains the desired state even when an operator creates resources through the Azure Portal. Before provisioning, calculate names and record full resource IDs. Use the exact names, region, SKU, network settings, tags, and security configuration in this inventory and the [manual provisioning runbook](manual-azure-provisioning-runbook.md).

ARM deployments are idempotent by resource type, scope, and name: a matching resource is managed/updated, not duplicated. However, a Bicep deployment can update properties that differ from the portal-created resource. Run `what-if` and review every change before deployment. Do not proceed if it predicts replacement, deletion, a second resource, an unexpected role assignment, or a security-setting change. Budget name mismatch is especially risky because a different name can create a second subscription budget.

For role assignments, avoid creating a second grant under a different assignment GUID. Prefer letting the approved Bicep deployment create deterministic assignments after confirming scope and principal IDs, or use the exact deterministic assignment IDs from the template. Never broaden a role scope to make adoption easier.

## References

- [Azure resource naming rules](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-name-rules)
- [Azure Storage account naming](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-name-rules#microsoftstorage)
- [Azure Key Vault naming](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-name-rules#microsoftkeyvault)
- [Azure App Service naming](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-name-rules#microsoftweb)
- [Azure Database for PostgreSQL resource naming](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-name-rules#microsoftdbforpostgresql)
