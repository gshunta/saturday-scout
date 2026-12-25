# Saturday Scout Azure Beta — Stage 3 Deployment Runbook

**Status:** Prepared for review only. Azure CLI 2.94.1 is authenticated to the operator-confirmed, enabled Saturday Scout subscription. Bicep CLI 0.49.2 and local validation are complete. Read-only subscription checks and subscription-scope ARM validation/what-if have been run as recorded below. No Azure resources were provisioned. Do not provision until the remaining pre-provisioning gates are closed and separate provisioning authorization is recorded.

**Reconciliation note (2026-12-24):** The operator-reviewed calculator estimate is $31.9657 recurring / $35.0407 including temporary operations resources. The East Asia transfer line is not an approved architectural requirement and should be removed from the next calculator revision unless a technical dependency is identified; retain full-month disk cost conservatively. Current provider, quota, name, budget, and ARM results appear in the [manual provisioning runbook](manual-azure-provisioning-runbook.md). See the [GBT naming inventory](azure-resource-naming.md) and [cost estimate](azure-cost-estimate.md).

## Pre-provisioning approval gates

- [x] Operator confirmed the intended tenant/subscription; Azure reports it enabled.
- [x] Operator approved the Central US calculator estimate: $31.9657 recurring / $35.0407 including 10 hours of `Standard_B2als_v2`, E4 32-GiB disk, and Standard static IPv4. Remove the unapproved East Asia transfer assumption in the next calculator revision; retain the full-month disk cost.
- [x] Linux App Service B1 quota is 0/1; provider-level validation and foundation what-if succeed for one B1 plan. The separate `Total Regional VMs` wildcard entry is 0 but does not block this deployment shape.
- [ ] Approved temporary VM family quota is still 0 for `Standard_B2als_v2` (`standardBasv2Family`); obtain an operator-approved quota solution or return for a separately approved alternative before deploying the migration VM. Do not substitute a SKU.
- [x] Required providers are registered. PostgreSQL 17/B1ms/32-GiB regional eligibility and current quota (0/384 cores; 0/40 Burstable) are verified; live capacity remains a deployment-time check. Standard IPv4 usage is 0/20.
- [x] VNet ranges are documented for overlap review; local Bicep and parameter templates compile and lint; isolated PostgreSQL 17 tests passed (233 passed, 0 failed, 0 skipped locally).
- [x] The Bicep OIDC subject default matches the workflow's `azure-beta` GitHub Environment subject, `repo:gshunta/saturday-scout:environment:azure-beta`.
- [ ] Configure that protected GitHub Environment to allow `main`, require reviewers, and set the documented nonsecret variables. Bootstrap and test the least-privilege Azure role; no cloud identity or role assignment has been created.
- [x] Current principal has subscription Owner and effective `*` actions; deployment, RBAC assignment, and budget actions are allowed subject to policy/deny constraints. Inherited policies require MFA for user resource writes/deletes; the write policy effect is Deny when MFA claims are absent. The region policy blocks West Europe only. No deny assignments were returned at subscription scope.
- [ ] A named operator and secure out-of-band process are assigned for DB role creation, Key Vault secrets/DP keys, assertion public-key configuration, and initial administrator bootstrap.
- [x] The beta resource group is fixed as `rg-gbt-saturdayscout-beta`; foundation what-if exposed suffix `nbeykbcn5q4mc`, and all global derived names were reported available. Availability is not reserved.
- [ ] A separate explicit authorization to provision Stage 3 resources is recorded.

These are pre-provisioning checks and do not require deployed resources. Do not hold foundation provisioning for tests that can only occur after creation.

### Historical Stage 2C Azure preflight record

This is the historical result from Stage 2C; the final pre-provisioning validation below supersedes these provider and quota findings.

Original 2026-12-16 provider and quota results follow for audit history only.

Subscription-scope ARM validation of `infra/deploy.bicep` succeeded with the approved parameter template and a synthetic resource-group name (`saturday-scout-beta-preflight`) because the actual name was not configured. Its what-if predicted exactly one Central US resource-group creation; no delete, modification, or unrelated resources were proposed. The synthetic group was not created. Foundation validation/what-if could not run because the actual resource group and foundation resources do not exist. Apps and VM validation/what-if must wait for their foundation resources and secret references.

Policy inspection found an inherited West Europe deny-region policy and MFA enforcement policies for user resource writes/deletes. The write policy effect is Deny when the user identity lacks MFA claims; it does not target Central US. No deny assignments were returned at subscription scope; management-group/tenant deny assignments and resource-level policy effects were not independently assessed. The current signed-in operator is an Owner with effective `*` actions, so ARM deployment, role assignment, and budget operations are permitted subject to MFA policy, deny assignments, and any policy constraints. The GitHub OIDC deployment principal's federated credential, protected-environment configuration, and least-privilege role still need bootstrap and post-bootstrap validation.

At the time of the original Stage 2C preflight, the saved calculator estimate was not available. The operator has since accepted the baseline in `azure-cost-estimate.md`. East Asia transfer is not an approved requirement; remove it from the next calculator revision unless technically required. Retain the disk charge for the full month for conservative budgeting.

### Final pre-provisioning Azure validation (2026-12-24)

- Subscription context is the operator-approved `Saturday Scout` subscription in the approved tenant; state `Enabled`. The only resource group is `rg-gbt-saturdayscout-beta` in Central US and it contains zero deployed resources. A separate read-only budget query confirmed the existing $50 monthly budget `budget-gbt-saturday-scout-monthly`, dates 2026-12-01 through 2028-11-30, actual $35/$45/$50 thresholds and a 100% forecast threshold. No duplicate budget exists.
- All required providers are registered, including Microsoft.Compute and Microsoft.Quota. Nothing was registered during this validation.
- PostgreSQL regional metadata lists version 17, Burstable Standard_B1ms, 32-GiB storage. The PostgreSQL Flexible Server quota API reports `cores` 0/384 and `standardBSFamily` 0/40 for Central US; enough for this one-vCore server at query time. This is not an allocation guarantee.
- Standard_B2als_v2 is listed in Central US (2 vCPU/4 GiB) with no SKU restrictions, but its Standard Basv2 family quota is 0. Total Regional vCPUs is 0/10. Standard IPv4 usage is 0/20; Standard public IPv4 usage is 0/20.
- Microsoft.Web reports B1 VMs 0/1 and `Total Regional VMs` 0. Full ARM validation and what-if for one B1 plan succeeded, so the total wildcard entry is not an additional blocker for the approved B1 deployment. Do not infer more than one B1 instance is allowed.
- Subscription-scope `what-if` for `infra/deploy.bicep` completed. It reports no changes to the existing budget and a resource-group tag modification only. Current RG tags are `Application=SaturdayScout`, `Environment=Beta`, `ManagedBy=Bicep`, `Organization Prefix=GBT`; Bicep proposes its standard lowercase keys/values. Review/approve that metadata change before any deployment.
- Foundation provider validation passed. Foundation what-if succeeded with 23 Create actions and no Modify/Delete actions; no resources were created. It derived suffix `nbeykbcn5q4mc`. Storage, Key Vault, PostgreSQL and all three App Service names were checked and reported globally available. App and VM what-if still wait for foundation outputs/dependencies.
- Subscription budget what-if reported no budget changes and only the known RG tag delta. Template-only ARM validation passed for all four entrypoints. Local Bicep build passed for all 15 templates, and all four parameter files compiled. No cloud resources were changed.

**Current recommendation: GO to begin the approved core foundation provisioning after the separate provisioning authorization is recorded.** B1 plan quota, provider-level validation, names and foundation what-if are now satisfactory. The temporary B2als_v2 VM and database migration/import step remain blocked by its zero Basv2-family quota; do not reach that step until the quota issue is resolved through an approved action. Review the RG tag delta before any Bicep deployment.

## Post-provisioning gates before dependent operations or beta launch

- [ ] After foundation creation, confirm the resource IDs/outputs, private DNS, delegated subnet, disabled PostgreSQL public access, and `VerifyFull` connectivity from the approved private path.
- [ ] After App Services are created disabled, test the protected OIDC deployment route and temporary SCM `/32` add/deploy/remove/verification. Do not enable app traffic until this succeeds.
- [ ] Observe App Service ingress proxy behavior and configure trusted forwarded headers only with verified peer addresses and hop count.
- [ ] After deploying the temporary VM, validate VM Agent/Run Command, DNS, private PostgreSQL TCP 5432, Key Vault, Storage service endpoint and required outbound HTTPS. Its Internet HTTPS egress is port-limited, not FQDN-limited.
- [ ] Complete security smoke tests, migration/import verification, cleanup checks, and all capacity acceptance criteria before inviting beta players.

## Required permissions and identities

| Operator/workload | Minimum capability to arrange |
|---|---|
| Infrastructure bootstrap operator | Create resource group and deployments at required scopes; register providers only if separately approved; create role assignments only at the approved resource scopes. Avoid broad subscription Owner. |
| GitHub OIDC user-assigned identity | OIDC federation subject `repo:gshunta/saturday-scout:environment:azure-beta`; `Website Contributor` or a reviewed custom equivalent at the beta resource group for App Service configuration and ZIP deployment; narrowly scoped deployment permissions for approved template updates. The GitHub environment must restrict the branch and require review. The workflow does not enable publishing credentials. |
| Player App Service identity | Read the Player RSA secret only; runtime DB secret; Player DP Blob container and wrapping key. |
| API/Admin App Service identities | Runtime DB secret; shared DP Blob container and wrapping key; API only gets public assertion verification configuration. |
| Temporary migration VM identity | Migration connection secret while the VM is active; CFBD secret only for an approved import. Both role assignments are temporary and must be removed. |
| Migration operator | Start/inspect Run Command; `Microsoft.Compute/virtualMachines/runCommands/write` on the VM. The operator does not SSH to the VM. |

The App Service plan is shared, but each site remains separate. The App Service SCM site is denied by default in Bicep. Do not enable SCM basic publishing authentication.

## 0. Read-only subscription preflight

Install/currently update Azure CLI and Bicep from trusted Microsoft sources. Sign in and inspect the current tenant/subscription context without switching it. Compare it to the operator-approved deployment record before using `az account set` or running any subscription-specific command. Do not print tokens or secret configuration. A Disabled subscription is a hard stop.

```bash
az login
az account show --query '{subscription:name,subscriptionId:id,tenantId:tenantId,user:user.name}' --output table
az account set --subscription "$AZURE_SUBSCRIPTION_ID"
az account show --query '{subscription:name,subscriptionId:id,tenantId:tenantId,state:state}' --output table

for provider in Microsoft.Resources Microsoft.Network Microsoft.DBforPostgreSQL Microsoft.Web Microsoft.Storage Microsoft.KeyVault Microsoft.ManagedIdentity Microsoft.Authorization Microsoft.Insights Microsoft.OperationalInsights Microsoft.Consumption Microsoft.Compute Microsoft.Quota; do
  az provider show --namespace "$provider" --query '{namespace:namespace,state:registrationState}' --output table
done

az webapp list-runtimes --os linux --output table
az appservice list-locations --sku B1 --linux-workers-enabled --output table
az postgres flexible-server list-skus --location centralus --output table
az rest --method get --url "https://management.azure.com/subscriptions/$AZURE_SUBSCRIPTION_ID/providers/Microsoft.DBforPostgreSQL/locations/centralus/resourceType/flexibleServers/usages?api-version=2025-08-01" --query 'value[].{name:name.value,current:currentValue,limit:limit,unit:unit}' --output table
az vm list-skus --location centralus --all --output table
az vm list-usage --location centralus --output table
```

These commands inspect, but do not register providers or allocate quota. Check storage, Key Vault, site, VM, and resource-group name availability using each provider's name-availability API for the final candidate names. Check subscription policy assignments and role-assignment permission before deployment. `az account show` confirms only the active CLI context, not that the account has every required resource permission.

## 1. Parameter setup and resource group

Use the four environment templates under `infra/parameters/`. They contain no secret material. Set values in the process environment through the approved secure operator environment; do not put passwords in shell arguments/history. The foundation parameter uses `SATURDAY_SCOUT_POSTGRES_ADMIN_PASSWORD` only for initial server creation. This is not the runtime or migration identity password.

```bash
az deployment sub validate \
  --name saturday-scout-beta-rg-validate \
  --location centralus \
  --template-file infra/deploy.bicep \
  --parameters infra/parameters/beta-resource-group.bicepparam

az deployment sub what-if \
  --name saturday-scout-beta-rg-review \
  --location centralus \
  --template-file infra/deploy.bicep \
  --parameters infra/parameters/beta-resource-group.bicepparam
```

Review the `what-if` output and approve it before running the following resource-creating command:

```bash
az deployment sub create \
  --name "saturday-scout-beta-rg-$(date -u +%Y%m%d%H%M%S)" \
  --location centralus \
  --template-file infra/deploy.bicep \
  --parameters infra/parameters/beta-resource-group.bicepparam
```

## 2. Foundation deployment

Check VNet CIDR overlap before using the example `10.42.0.0/16` range. Confirm the parameter template's alert recipients, budget start date, GitHub OIDC subject, and secure administrator input. Run validation and `what-if` first:

```bash
az deployment group validate \
  --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --name saturday-scout-beta-foundation-validate \
  --template-file infra/main.bicep \
  --parameters infra/parameters/beta-foundation.bicepparam

az deployment group what-if \
  --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --name saturday-scout-beta-foundation-review \
  --template-file infra/main.bicep \
  --parameters infra/parameters/beta-foundation.bicepparam
```

After independent review/approval of the `what-if`:

```bash
az deployment group create \
  --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --name "saturday-scout-beta-foundation-$(date -u +%Y%m%d%H%M%S)" \
  --template-file infra/main.bicep \
  --parameters infra/parameters/beta-foundation.bicepparam
```

Verify PostgreSQL public access is disabled, delegated subnet and private DNS link are present, the normal server FQDN resolves privately, `VerifyFull` works, and the B1/PostgreSQL SKUs match. Do not apply migrations yet. Save the foundation outputs securely as nonsecret deployment metadata.

## 3. Secure bootstrap and App Services

1. Through an approved private operator path, initialize separate PostgreSQL runtime and migration roles. Grant runtime only application-required DML privileges; do not grant database creation/ownership. Store separate connection strings in Key Vault. Do not print them.
2. Create the two Data Protection wrapping keys and ring containers using the approved process. Provision the Player 3072-bit private PEM as a versioned Key Vault secret; API gets public key material and matching key ID only. Do not put private material into Bicep output, app packages, or GitHub artifacts.
3. Bootstrap the GitHub OIDC identity's least-privilege Azure deployment role separately. Its configured subject must exactly match `repo:gshunta/saturday-scout:environment:azure-beta`; validate this through a protected `main` workflow run after the GitHub Environment and Azure role are configured.
4. Fill the nonsecret app parameters from the foundation outputs and exact hostname/configuration values. Ensure Player signing-key secret URI is version-pinned. Keep trusted proxy forwarding disabled until observed ingress peers are known.
5. Run `az deployment group validate` and `what-if` for `infra/apps.bicep` with `infra/parameters/beta-apps.bicepparam`, then review. Its first deployment uses `appsEnabled=false`.
6. After app identities are provisioned, verify only the intended container/key/secret scoped role assignments exist and Key Vault references resolve. Then review and deploy a second app-template update with `appsEnabled=true`.

## 4. Database migrations and initial import

The migration VM is independent and is never included in the foundation deployment. Its subnet disables default outbound; the template attaches a Standard static public IP and NSG. Inbound traffic is denied and no SSH/RDP rule is created. Outbound database traffic is limited to TCP 5432 and the PostgreSQL delegated subnet CIDR; outbound HTTPS is allowed for Run Command, Key Vault, Storage service endpoint, package repositories, and CFBD. The `Internet:443` rule is not a destination FQDN allowlist. The VM Agent must retain Azure platform connectivity. Validate that Run Command returns output before relying on it. Run Command scripts are noninteractive and output is limited; never echo connection strings, CFBD keys, passwords, or tokens.

Before deployment select a supported, quota-available VM SKU and update the saved calculator. Set the documented `SATURDAY_SCOUT_BETA_*` nonsecret values and operator SSH public key in the secure deployment environment. The parameter file leaves `enableCfbdSecretAccess=false`; enable that access only for an explicitly approved import. Run the validation and review commands first:

```bash
az deployment group validate \
  --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --name saturday-scout-beta-migration-vm-validate \
  --template-file infra/operations/migration-vm.bicep \
  --parameters infra/parameters/beta-migration-vm.bicepparam

az deployment group what-if \
  --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --name saturday-scout-beta-migration-vm-review \
  --template-file infra/operations/migration-vm.bicep \
  --parameters infra/parameters/beta-migration-vm.bicepparam
```

After the separate operator approval for this temporary task, deploy it with an incremental resource-group deployment:

```bash
az deployment group create \
  --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --name "saturday-scout-beta-migration-vm-$(date -u +%Y%m%d%H%M%S)" \
  --mode Incremental \
  --template-file infra/operations/migration-vm.bicep \
  --parameters infra/parameters/beta-migration-vm.bicepparam
```

Take and verify a backup first. Use the VM identity to retrieve the migration secret without displaying it, export it only within the process executing the reviewed migration artifact, and run migrations for both `SaturdayScoutDbContext` and `ScoutIdentityDbContext`. Never run migrations in web-app startup.

The foundation creates a private `ops-artifacts` Blob container. The temporary VM identity has `Storage Blob Data Reader` there. The GitHub deployment identity has no Storage data-plane role because the current workflow does not upload these artifacts. Storage network rules allow only the App Service and operations subnets through Microsoft.Storage service endpoints. For a manual operator upload, use a named operator identity with an explicitly approved, temporary container-scoped `Storage Blob Data Contributor` assignment. First verify that the current egress address is not already an intentional Storage firewall rule, add a temporary `/32`, upload with Entra auth, remove the exact IP rule and role assignment, and confirm both are absent:

```bash
set -Eeuo pipefail
export STORAGE_ACCOUNT_NAME="$SATURDAY_SCOUT_BETA_STORAGE_ACCOUNT_NAME"
export ARTIFACT_CONTAINER=ops-artifacts
export OPERATOR_EGRESS_IP="$(curl --fail --silent --show-error --ipv4 https://api.ipify.org)"
# Use a separately authorized deployment operator; do not use a shared key or SAS.
export OPERATOR_OBJECT_ID='<approved-operator-object-id>'
export ARTIFACT_CONTAINER_ID='<ops-artifacts-container-resource-id>'
temporary_role_assignment_id=''
firewall_rule_may_exist=0
cleanup_artifact_upload_access() {
  if (( firewall_rule_may_exist )); then
    az storage account network-rule remove --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
      --account-name "$STORAGE_ACCOUNT_NAME" --ip-address "${OPERATOR_EGRESS_IP}/32" || true
  fi
  if [[ -n "$temporary_role_assignment_id" ]]; then
    az role assignment delete --ids "$temporary_role_assignment_id" || true
  fi
}
trap cleanup_artifact_upload_access EXIT
# Inspect existing network rules first; do not remove an existing rule that predates this operation.
existing_ip_rules="$(az storage account network-rule list --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --account-name "$STORAGE_ACCOUNT_NAME" --query ipRules --output json)"
if jq -e --arg cidr "${OPERATOR_EGRESS_IP}/32" 'any(.[]?; .ipAddressOrRange == $cidr)' \
  <<<"$existing_ip_rules" >/dev/null; then
  echo 'The operator address already has a Storage firewall rule; stop and use a separately reviewed upload path.' >&2
  exit 1
fi
temporary_role_assignment_id="$(az role assignment create --assignee-object-id "$OPERATOR_OBJECT_ID" \
  --assignee-principal-type User --role 'Storage Blob Data Contributor' \
  --scope "$ARTIFACT_CONTAINER_ID" --query id --output tsv)"
firewall_rule_may_exist=1
az storage account network-rule add --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --account-name "$STORAGE_ACCOUNT_NAME" --ip-address "${OPERATOR_EGRESS_IP}/32"
az storage blob upload --auth-mode login --account-name "$STORAGE_ACCOUNT_NAME" \
  --container-name "$ARTIFACT_CONTAINER" --name "reviewed/<artifact-name>" \
  --file "<local-artifact-path>" --overwrite false --output none
az storage account network-rule remove --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --account-name "$STORAGE_ACCOUNT_NAME" --ip-address "${OPERATOR_EGRESS_IP}/32"
firewall_rule_may_exist=0
az role assignment delete --ids "$temporary_role_assignment_id"
temporary_role_assignment_id=''
az storage account network-rule list --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" \
  --account-name "$STORAGE_ACCOUNT_NAME" --query ipRules --output table
trap - EXIT
```

If upload fails, remove the just-added rule in a shell `trap`/finally procedure and verify cleanup. If egress IP was already present, use a separately reviewed upload path rather than removing it. The current workflow does not automate migration artifact upload. The VM downloads the reviewed artifact via its managed identity and Storage service endpoint. Do not use account keys or SAS tokens. Never place credentials or database connection strings in artifacts, private source clones using long-lived tokens, or VM Run Command arguments. Run the existing importer only with its explicit season/week and live approval procedure. Confirm CFBD budget and import counts before a live request. Do not import unapproved weeks.

### Temporary VM cleanup

Before deleting the VM, capture its system principal ID and the attached OS disk name from the deployment outputs/resource metadata. Remove the temporary Key Vault and Blob role assignments while their scopes still exist, and revoke/rotate the migration DB credential if the operation is complete. Then remove all VM resources:

```bash
az role assignment list --all --assignee-object-id "$TEMP_VM_PRINCIPAL_ID" --query '[].id' --output tsv
# Review the returned assignments and delete only the VM's temporary secret/container assignment IDs:
az role assignment delete --ids "$MIGRATION_SECRET_ROLE_ASSIGNMENT_ID"
az role assignment delete --ids "$CFBD_SECRET_ROLE_ASSIGNMENT_ID"  # only if the optional import role was created
az role assignment delete --ids "$OPS_ARTIFACT_READER_ROLE_ASSIGNMENT_ID"
az vm delete --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" --name "$SATURDAY_SCOUT_TEMP_VM_NAME" --yes --delete-os-disk true
az network nic delete --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" --name "${SATURDAY_SCOUT_TEMP_VM_NAME}-nic"
az network nsg delete --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" --name "${SATURDAY_SCOUT_TEMP_VM_NAME}-nsg"
az network public-ip delete --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" --name "${SATURDAY_SCOUT_TEMP_VM_NAME}-pip"
```

The role-assignment IDs must be recorded at creation; do not delete every assignment for the VM identity blindly. Verify the VM, disk, NIC, NSG, public IP, and all temporary assignments are absent. Remove temporary script/artifact files from the VM and rotate/delete the migration secret if no longer needed.

## 5. GitHub Actions deployment and SCM restrictions

`.github/workflows/deploy-azure-beta.yml` is a manually dispatched workflow protected by the `azure-beta` GitHub Environment. It serializes beta deployments, runs .NET and React tests with a disposable PostgreSQL service, builds packages, logs in using OIDC, observes the runner's current egress IPv4, adds a unique `/32` SCM allow rule to each app, deploys with `az webapp deploy`, then removes and verifies those exact rules in an `always()` cleanup step. It never enables SCM basic auth. The current workflow deploys application packages; it does not yet upload the migration/import artifact to Blob. Azure documents Entra-authenticated `az webapp deploy` when basic authentication is disabled (Azure CLI 2.48.1 or later); validate the installed CLI and actual tenant/App Service path before the first release.

GitHub-hosted runner egress is dynamic and GitHub does not recommend treating its standard runner ranges as static allowlists. The observed runner IP may differ by network route or change during the job. Validate the IP probe against actual SCM logs/network path before relying on this strategy. If the exact observed `/32` fails, do not broaden to all GitHub ranges: use a GitHub larger runner with static IP (additional cost) or an approved private/self-hosted deployment runner. These are alternatives requiring a decision.

Workflow environment variables (not secrets) required in the protected `azure-beta` GitHub Environment: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `AZURE_RESOURCE_GROUP`, `SATURDAY_SCOUT_PLAYER_APP_NAME`, `SATURDAY_SCOUT_API_APP_NAME`, and `SATURDAY_SCOUT_ADMIN_APP_NAME`. Ensure the UAMI federated credential subject matches the repository's GitHub Environment subject. No Azure client secret is used.

### Stale SCM rule recovery

If a hard runner termination prevents the cleanup step, use a separately approved operator session. Locate only rules named `gha-<workflow-run-id>-<run-attempt>` and confirm no active deployment uses that run. Then remove the exact stale rule from all three apps and verify it is absent:

```bash
az webapp config access-restriction show --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" --name "$APP_NAME" --query scmIpSecurityRestrictions --output json
az webapp config access-restriction remove --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" --name "$APP_NAME" --rule-name "$STALE_GHA_RULE_NAME" --scm-site
az webapp config access-restriction show --resource-group "$SATURDAY_SCOUT_BETA_RESOURCE_GROUP" --name "$APP_NAME" --query scmIpSecurityRestrictions --output json
```

Do not remove unrelated SCM rules. Record the before/after rules and verify SCM unmatched action remains `Deny`.

## 6. Post-deployment verification, cost, and rollback

Verify `/health/live` and `/health/ready` on all hosts; HTTPS-only/TLS 1.2; no redirects for health responses; exact `AllowedHosts`; Player React/auth/BFF and API RS256 flow; Admin MFA; cookie isolation; PostgreSQL private DNS and `VerifyFull`; Key Vault references; DP ring persistence after restart; SCM basic auth disabled; temporary SCM rule absent; storage and database public access disabled; logs contain no secrets; and budget alerts are scoped/active.

Compare actual Cost Management spend and meters to the saved calculator estimate immediately after deployment and during the first week. Alerts at $35/$45/$50 notify only. Delete temporary operations resources and reconcile the first-month VM, public IP, OS disk, and data transfer charges.

For application rollback, redeploy the last reviewed immutable package through the same workflow. For database changes, restore from the verified backup or use an approved forward-fix; do not assume an application rollback reverses a schema migration. For infrastructure, use incremental Bicep after reviewing `what-if`; do not use complete mode or delete shared resources blindly. Stop rollout if readiness, authentication, DB TLS, or pick-integrity checks fail.
