# Saturday Scout Azure Beta — Manual Provisioning Runbook

**Status:** planning instructions only. No Azure resources are created by this document. The core foundation is technically ready to begin after explicit provisioning authorization. Do not provision the temporary migration VM or run database migration/import operations until the Standard Basv2 family quota blocker below is resolved through separately approved means.

This runbook is for hands-on Azure Portal provisioning. The modular Bicep templates remain the source of truth and must describe the same resource IDs and configuration. Manual creation does not authorize drift from the approved architecture. See the [resource naming inventory](azure-resource-naming.md), [architecture](azure-architecture.md), [cost estimate](azure-cost-estimate.md), and [`infra/README.md`](../../infra/README.md).

## 1. Approval gates before creating resources

1. Confirm the active Azure tenant and the dedicated Saturday Scout subscription, then verify the subscription is enabled. Do not select a subscription by display name alone.
2. The existing $50 subscription budget is `budget-gbt-saturday-scout-monthly`; it is present with $35/$45/$50 actual alerts plus a 100% forecast alert. Its period is 2026-12-01 through 2028-11-30. Do not create another budget. The Bicep budget module was aligned to these observed settings; re-run subscription what-if before any later deployment.
3. The operator-reviewed Central US Azure Pricing Calculator estimate is accepted: $31.9657 recurring and $35.0407 including temporary operations infrastructure. The next calculator revision must remove the unapproved East Asia transfer assumption unless a technical dependency is identified. Retain the full monthly E4 disk charge for conservative planning; see [cost estimate](azure-cost-estimate.md).
4. Linux B1 App Service quota is now 0/1 and foundation provider validation plus what-if succeeds. The separate Microsoft.Web `Total Regional VMs` wildcard entry remains 0, but it did not block the B1 plan in ARM validation/what-if. **The temporary `Standard_B2als_v2` VM remains blocked:** its `standardBasv2Family` VM quota is 0. Do not substitute a different VM size or request quota without approval.
5. Confirm the approved VNet CIDR does not overlap connected networks. Confirm App Service inbound proxy behavior, SCM deployment path, GitHub OIDC bootstrap, allowed domains, and administrator notification recipients.
6. Review current Bicep `what-if` output for exact names and configuration. Manual portal resources must use exact planned names, types, scopes, and parent resources. Stop on replacement, deletion, second resource, or unexplained update.

## 1.1 Read-only preflight results (2026-12-24)

- The authenticated target subscription `Saturday Scout` is **Enabled** in the approved GlenBridgeTechnology tenant. The approved resource group `rg-gbt-saturdayscout-beta` exists in `centralus` and currently contains **zero Azure resources**. The subscription inventory found no deployed workload resources; the existing subscription budget is the only approved cost-control object found.
- All required providers are now registered, including `Microsoft.Compute` and `Microsoft.Quota`. No provider was registered during this validation.
- PostgreSQL regional metadata lists engine version 17, Burstable `Standard_B1ms` (1 vCore), and 32 GiB storage. The Central US Flexible Server quota endpoint reports `cores` 0/384 and `standardBSFamily` 0/40, so one B1ms is within the observed subscription quota. This does not guarantee live capacity at deployment time.
- `Standard_B2als_v2` is listed in Central US with 2 vCPUs / 4 GiB and an empty SKU restrictions list. Compute quota is 0/10 Total Regional vCPUs, 0/10 Standard BS family, and **0 for Standard Basv2 family**. The approved B2als_v2 is a Basv2 SKU; its family quota is insufficient. Do not deploy the migration VM until this changes through separately approved means.
- Standard IPv4 usage is 0 of 20; Standard public IPv4 usage is 0 of 20. This indicates available quota at the time of query, subject to subscription policy and regional allocation.
- Microsoft.Web quota reports B1 VMs 0/1. The `Total Regional VMs` wildcard quota is 0, but full provider-level validation and foundation what-if both succeeded for the one Linux B1 plan. The reported wildcard did not prevent this approved deployment shape.
- Foundation provider validation passed. Foundation what-if succeeded with **23 Create actions and no Modify/Delete actions**, because the resource group is empty. It exposed suffix `nbeykbcn5q4mc`; the names and global checks are below. What-if used dummy secure values and did not create resources.
- Subscription-scope budget `what-if` completed. It proposed no budget changes; it proposed only resource-group tag changes on the existing RG (`Environment`, `Organization Prefix`, and `organization`). Review that metadata delta before a future deployment; this check made no changes.
- The exact derived names were checked and reported available: PostgreSQL `psql-gbt-scout-beta-cu-nbeykbcn5q4mc`; Storage `stgbtscoutbetanbeykbcn5q`; Key Vault `kvgbtscoutbetanbeykbcn5q`; and Player/API/Admin `app-gbt-scout-beta-{player|api|admin}-nbeykbcn5q4mc`. Availability is time-sensitive and is not a reservation.
- PostgreSQL database name `saturday_scout` is syntactically valid and appears in successful ARM what-if as a database child resource. Final acceptance still occurs during deployment; preserve this name unless Azure rejects it, then return for approval.

## 2. Deterministic names before provisioning

The fixed resource group is `rg-gbt-saturdayscout-beta`. Foundation resource suffixes are based on `uniqueString(resourceGroup().id)`, so the suffix does not need to be guessed. Storage and Key Vault names use the first ten suffix characters.

The resource group already exists. Do not create a duplicate. The B1 quota blocker is resolved for one plan; the full foundation what-if was rerun successfully on 2026-12-24. Before any future deployment, rerun a **what-if only** for `infra/main.bicep` using `infra/parameters/beta-foundation.bicepparam`. Provide required values through a protected process environment; do not type secrets into shell command arguments or commit parameter files. Inspect planned names/IDs and record them in the operator's secure deployment record. The temporary VM remains blocked by zero Standard Basv2 family quota.

Example command shape (non-deploying):

```bash
az deployment group what-if \
  --resource-group rg-gbt-saturdayscout-beta \
  --template-file infra/main.bicep \
  --parameters infra/parameters/beta-foundation.bicepparam
```

The command can fail if subscription permissions, quotas, provider validation, or secure parameter input are unavailable. That is a stop condition, not permission to improvise names or use a create deployment. A previous foundation deployment's `resourceNames` and `resourceSuffix` outputs can also be used after verifying its resource-group ID matches the approved RG.

## 3. Resource dependency order and exact configuration

Use Central US (`centralus`) for regional resources. Apply tags from the environment templates: `application=SaturdayScout`, `organization=GBT`, `environment=beta`, `managedBy=Bicep`; add `workload` and `lifecycle` tags where the Bicep modules specify them. Names are listed in the [complete inventory](azure-resource-naming.md).

### 3.1 Resource group, budget, and cost controls

- Resource group: `rg-gbt-saturdayscout-beta`, Central US.
- Budget: existing subscription-level `budget-gbt-saturday-scout-monthly`, $50/month, period 2026-12-01 through 2028-11-30, actual alerts at $35/$45/$50 and forecast alert at $50. Verify current values read-only; do not create a duplicate.
- Portal verification path: `Home → Cost Management + Billing → Budgets → budget-gbt-saturday-scout-monthly`. Confirm subscription scope, monthly grain, amount, dates, thresholds, operators, forecast alert, and recipients without copying recipient addresses into source control.
- Notification thresholds: $35, $45, and $50 (70%, 90%, 100% of $50) with approved operator recipients. Alerts notify; they are not a spending cap.
- `beta-resource-group.bicepparam` names the existing budget explicitly and reads start/end dates from `SATURDAY_SCOUT_BUDGET_START_DATE` and `SATURDAY_SCOUT_BUDGET_END_DATE`. The Bicep notification rules now match the observed thresholds/operators and forecast alert. Before any subscription-scope deployment, run `what-if` and verify it does not create a second budget or change amount, period, notifications, or recipients.

### 3.2 Network foundation

Create the VNet before private database and app network connections:

| Setting | Value |
|---|---|
| VNet | `vnet-gbt-scout-beta-cu` |
| Address space | `10.42.0.0/16` (confirm no overlap first) |
| App Service integration subnet | `snet-appservice-integration`, `10.42.0.0/26`, delegation `Microsoft.Web/serverFarms`, Microsoft.Storage service endpoint |
| PostgreSQL delegated subnet | `snet-postgres-delegated`, `10.42.1.0/27`, delegation `Microsoft.DBforPostgreSQL/flexibleServers` |
| Operations subnet | `snet-operations`, `10.42.2.0/27`, default outbound access disabled, Microsoft.Storage service endpoint |
| Private DNS zone | `private.postgres.database.azure.com` |
| DNS VNet link | `{vnetName}-link`, registration disabled |

Do not enable public database firewall access. Do not create a NAT Gateway, Azure Firewall, VPN, or Private Endpoint; none is part of the approved architecture. App Service VNet integration is outbound-only and does not make web or SCM ingress private.

### 3.3 PostgreSQL Flexible Server

After delegated subnet and private DNS exist, create the server using its calculated name:

| Setting | Value |
|---|---|
| Engine/version | PostgreSQL Flexible Server 17 |
| Tier/SKU | Burstable / `Standard_B1ms` |
| Storage | 32 GiB, auto-grow disabled |
| Availability | Single zone; HA disabled |
| Backups | 7 days, geo-redundancy disabled |
| Networking | Private access / delegated subnet `snet-postgres-delegated`; link the approved private DNS zone; public network access disabled |
| Transport | `require_secure_transport=ON`; applications use `Ssl Mode=VerifyFull` with server FQDN |
| Database | `saturday_scout` (retain pending provider validation) |

Use a secure, generated administrator bootstrap password. It is not the application's runtime credential. Do not place credentials in a parameter file, CLI argument, ticket, transcript, or log. After server creation, use the approved private operations path to create separate least-privilege runtime and migration logins; do not use the server administrator as an application login. Run both EF Core context migrations explicitly from the migration environment, not app startup. Verify private DNS resolution and VerifyFull TLS before importing data.

### 3.4 Storage and Key Vault

Storage account (derived name): StorageV2, Standard LRS, Hot, HTTPS-only, TLS 1.2 minimum, anonymous Blob access disabled, shared-key access disabled, public endpoint ACL default Deny, and VNet rules only for the app and operations subnets. Containers are private: `dp-player`, `dp-shared`, and `ops-artifacts`. Do not assume RBAC bypasses the Storage firewall. Validate access from each approved network path.

Key Vault (derived name): Standard tier, Azure RBAC authorization, soft delete enabled for 90 days, purge protection enabled. Provision RSA 2048 wrapping keys `dp-player` and `dp-admin-api` with wrap/unwrap operations. Add secrets out of band only after reviewing their consumer and scope:

- `saturday-scout-runtime-db-connection`: runtime connection string using VerifyFull.
- `saturday-scout-migration-db-connection`: separate migration identity connection string.
- `saturday-scout-player-api-rsa`: Player private signing PEM, version-pinned in Player configuration only.
- `cfbd-api-key`: only if a live import is separately approved; temporary VM access only during that task.

Never put secret contents in Bicep parameter files or outputs. Grant app system-assigned identities only container/key/secret scope permissions specified in the Bicep templates: Player ring container + Player wrapping key + Player signing/runtime secrets; API/Admin shared ring container + shared wrapping key + runtime secret; temporary VM migration secret (and CFBD secret only when explicitly enabled). API receives only the assertion public key. Keep Admin and API away from Player private key.

### 3.5 Monitoring

Create `log-gbt-scout-beta-cu` (PerGB2018, 30-day retention, 1 GB/day cap) and workspace-based `appi-gbt-scout-beta-cu`. Diagnostic setting name: `gbt-scout-minimal`. Use the minimal categories in Bicep and monitor actual ingestion; do not enable verbose request-body or secret-bearing telemetry. Liveness remains dependency-independent; configure App Service Health Check path `/health/ready` after app deployment.

### 3.6 Shared App Service Plan and three apps

Create one Linux App Service Plan `asp-gbt-scout-beta-linux-b1`, Basic B1, capacity 1. Create three separate Linux .NET 10 App Services using the calculated names `app-gbt-scout-beta-{player|api|admin}-{suffix}`. Configure:

- `httpsOnly=true`; minimum TLS 1.2 on app and SCM; always-on enabled; HTTP/2 enabled; WebSockets enabled; FTP/FTPS disabled; remote debugging disabled.
- Managed identity: system-assigned on each app.
- VNet integration: `snet-appservice-integration`.
- Health Check path `/health/ready`.
- SCM/Kudu basic publishing authentication disabled; SCM default deny until the approved GitHub OIDC deployment mechanism and runner IP restriction are validated. Do not add broad GitHub IP ranges.
- Site public ingress remains enabled for invited beta users; restrict Admin access using the approved application MFA/authZ and any separately approved access control, not by assuming VNet integration is inbound privacy.
- Production environment explicitly set to `ASPNETCORE_ENVIRONMENT=Production`; do not provide a conflicting `DOTNET_ENVIRONMENT`.
- Exact `AllowedHosts` to the actual Azure hostnames and approved custom domains; no wildcard.
- Database connection via Key Vault reference to runtime secret; startup enforces `Ssl Mode=VerifyFull`.
- Data Protection: Player uses its own Blob/key/application name `SaturdayScout.Player.v1`; API and Admin share `SaturdayScout.SharedIdentity.v1`, Blob, and wrapping key.
- Player `ApiAssertion__PrivateKeyPem` is a version-pinned Key Vault reference. Only Player's identity may read it. API gets matching public PEM and key ID; all issuer/audience/client/key ID values must match. Do not enable sites until reference resolution and RBAC are verified; then enable and smoke-test.
- `TrustedReverseProxy__Enabled=false` until inbound proxy peers and forwarded chain have been verified in Azure. Do not guess proxy ranges.

Review the exact app settings in `infra/apps.bicep`; no credential belongs in a nonsecure setting. Preserve separate cookie schemes and Admin MFA.

### 3.7 GitHub OIDC deployment identity

The desired user-assigned identity is `id-gbt-scout-beta-gha`, with federated credential `github-main` for issuer `https://token.actions.githubusercontent.com`, audience `api://AzureADTokenExchange`, subject `repo:gshunta/saturday-scout:environment:azure-beta`. The GitHub environment must restrict deployment to `main` and require reviewer approval. Bootstrap least-privilege deployment/RBAC permissions separately; do not grant subscription Owner for convenience. Confirm the workflow's temporary SCM restriction cleanup and recovery procedure before use.

## 4. Temporary migration/import VM (separate approval)

Deploy `infra/operations/migration-vm.bicep` only for a specifically approved migration/import task. It is not part of foundation deployment and must not be left running.

- Use `snet-operations`; use an operator-selected VM name and `Standard_B2als_v2` (2 vCPUs, 4 GiB RAM), the approved 10-hour/month estimate SKU. Central US SKU metadata has no restrictions, but the current `standardBasv2Family` quota is 0. Do not provision this VM until that family quota is resolved through separately approved means; recheck quota and live capacity then.
- Attach Standard static IPv4 public IP for explicit outbound; NSG denies all inbound, with no SSH/RDP allowance. Use Azure VM Run Command, not public remote administration.
- Outbound NSG permits AzureCloud HTTPS for Run Command, private PostgreSQL TCP 5432 to the delegated subnet, Azure Key Vault HTTPS, Storage HTTPS, and Internet HTTPS for package repositories/CFBD. Internet egress is not FQDN-filtered, so minimize runtime and permissions.
- Use system-assigned identity; migration DB secret access only, plus `cfbd-api-key` only for separately approved import. Download reviewed migration artifacts through private Storage `ops-artifacts` with scoped role; do not use account keys/SAS.
- Verify Azure VM Agent and Run Command connectivity before transferring work. Never pass passwords/secrets as Run Command arguments or print them.
- No inbound Internet access is permitted; the NSG denies all inbound traffic and no SSH/RDP rule is configured. The Standard static IPv4 exists only to provide explicit outbound connectivity.
- Limit runtime to about 10 hours/month. After each operation, remove the VM, E4 32-GiB Standard SSD LRS OS disk, NIC, NSG, public IP, and temporary role assignments, then verify each is absent. Retain database backups and migration audit artifacts according to approved retention.

## 5. Post-provisioning validation and Bicep adoption

Before the applications receive traffic, verify:

1. The exact resource IDs and names match the naming inventory and Bicep what-if; no duplicate budget exists.
2. PostgreSQL has public access disabled, private DNS resolution works from app/ops subnets, TLS VerifyFull succeeds, and database roles are separate.
3. Storage public access is denied; app/ops subnet access works; no account key/SAS is used.
4. Key Vault RBAC is least-privilege and reference health reports resolved without displaying secret values.
5. Player private key and API public key match; issuer/audience/client/key ID align; API rejects unknown key IDs.
6. Player and Admin/API Data Protection rings are isolated/shared as specified and survive restart.
7. HTTPS-only/TLS, AllowedHosts, SCM restrictions, reverse-proxy behavior, Admin MFA, cookies, rate limiting, health probes, and React/BFF routes pass smoke tests.
8. After manually creating resources, run `what-if` for each applicable Bicep entry point. Review every proposed change. Exact same type/scope/name is how ARM adopts a portal-created resource; this is not proof that all properties match. Do not deploy if Bicep proposes replacement/deletion, an unexpected second object, or unreviewed permission/configuration changes.
9. Budget: use the existing exact name. A name mismatch can add a second budget; a same-name deployment can alter the budget period or notifications. Compare amount, period, and alert recipients before any deployment.
10. Complete capacity acceptance for 15 concurrent active players and the separate peak profile in the architecture plan. B1 capacity has not yet been demonstrated.

## 5.1 Azure Portal navigation for manual resource creation

Use the portal only after all pre-provisioning gates are approved. The portal labels may change; verify the resource type/API and exact name against the relevant Bicep module before selecting **Review + create**. Stop before final creation if the portal cannot express a required security setting.

1. **Resource group (already present):** `Home → Resource groups → rg-gbt-saturdayscout-beta → Overview`. Confirm subscription, Central US, and inspect tags. Current tags differ from Bicep's desired tags; a future subscription `what-if` predicts tag changes. Review them as an explicit metadata delta before deploying Bicep.
2. **Virtual network and subnets** (`infra/modules/network-private.bicep`): `Home → Virtual networks → Create → Basics / IP addresses / Security`. Select the approved subscription/resource group and Central US. Enter `vnet-gbt-scout-beta-cu`, `10.42.0.0/16`, and the three subnet prefixes from §3.2. In subnet configuration set `Microsoft.Web/serverFarms` delegation on the App Service subnet and `Microsoft.DBforPostgreSQL/flexibleServers` on the database subnet. Add the Microsoft.Storage service endpoint to App Service and operations subnets; keep operations default outbound disabled. Verify no overlap before creation.
3. **Private DNS** (`infra/modules/network-private.bicep`): `Home → Private DNS zones → Create`. Create `private.postgres.database.azure.com`; then open the zone → `Virtual network links → Add`, link the approved VNet with registration disabled. Verify the link and the server's private DNS configuration.
4. **PostgreSQL** (`infra/modules/postgres-flexible-private.bicep`): `Home → Azure Database for PostgreSQL flexible servers → Create → Networking`. Use PostgreSQL 17, Burstable `Standard_B1ms`, 32 GiB, single zone/no HA, 7-day local backup, auto-grow disabled, delegated private access, the PostgreSQL subnet and private DNS zone, public access disabled. Set `saturday_scout` as the database name where the selected creation flow exposes it; otherwise create the child database through the approved private migration path. Enable `require_secure_transport=ON`. Current PostgreSQL quota is sufficient, but recheck live service capacity. The one-plan Linux B1 quota is 0/1 and passed ARM validation/what-if; the unrelated `Total Regional VMs` wildcard value of zero did not block this shape.
5. **Storage** (`infra/modules/storage-dp-rings.bicep`): `Home → Storage accounts → Create`. Use the exact derived name from Bicep, Standard/StorageV2, LRS, Hot, HTTPS-only, TLS 1.2, anonymous access disabled, shared-key access disabled, and public network ACL default Deny. Add only the approved App Service and operations subnet rules; create private containers `dp-player`, `dp-shared`, `ops-artifacts`. Verify data-plane access from the intended subnet because RBAC does not bypass the storage firewall.
6. **Key Vault** (`infra/modules/key-vault.bicep`): `Home → Key vaults → Create`. Use the exact derived name, Central US, Standard, Azure RBAC authorization, soft delete and purge protection. After creation, open `Access control (IAM)` to verify scoped managed-identity role assignments, then `Objects → Keys` for `dp-player` and `dp-admin-api`; add approved secret values only via the separate secure bootstrap process. Never place values in portal notes, deployment outputs, or screenshots.
7. **Monitoring** (`infra/modules/monitoring.bicep`, `postgres-diagnostics.bicep`, `app-diagnostics.bicep`): `Home → Log Analytics workspaces → Create`; use `log-gbt-scout-beta-cu`, Central US, 30-day retention and the Bicep daily cap. Then `Home → Application Insights → Create`, workspace-based, using `appi-gbt-scout-beta-cu`. Configure diagnostic settings from each resource's `Monitoring → Diagnostic settings` to the workspace, matching the module's minimal categories.
8. **App Service plan and sites** (`infra/modules/app-service-plan.bicep`, `web-app.bicep`, `infra/apps.bicep`): `Home → App Service plans → Create` for `asp-gbt-scout-beta-linux-b1`, Linux, Central US, Basic B1, one worker. Then `Home → App Services → Create → Web App` three times for the exact derived Player/API/Admin names, Linux .NET 10 runtime, same plan. Configure `Settings → Configuration` only with nonsecret values and Key Vault references; `Networking → VNet integration` to the integration subnet; `Configuration → General settings` for Always On, WebSockets, HTTP/2, HTTPS-only and TLS; `Health check` `/health/ready`; TLS minimum 1.2; disable FTP, remote debugging, SCM basic auth and SCM access until the reviewed deployment path is enabled. Set `ASPNETCORE_ENVIRONMENT=Production`, exact AllowedHosts and reviewed trusted proxy settings. Keep app ingress public for invited users; VNet integration is outbound only.
9. **Identity/RBAC** (`infra/apps.bicep` role assignments): On each site, `Settings → Identity → System assigned → On`, save, record its principal ID, then use each target resource's `Access control (IAM) → Add role assignment` only for the exact role/scope in the Bicep access matrix. Player alone receives its signing secret. Admin/API share only their shared Data Protection resources. Never grant a broad subscription role for convenience.
10. **GitHub OIDC** (`infra/modules/github-oidc.bicep`): Create/verify the UAMI from `Home → Managed identities`, then `Federated credentials → Add credential` with issuer `https://token.actions.githubusercontent.com`, audience `api://AzureADTokenExchange`, subject `repo:gshunta/saturday-scout:environment:azure-beta`. Configure the GitHub `azure-beta` environment to allow `main` and require reviewer approval. Grant deployment RBAC separately and minimally. Do not enable broad SCM IP access or SCM basic authentication.
11. **Temporary operations VM** (`infra/operations/migration-vm.bicep`): Only after a separate operations approval and resolution of the zero Standard Basv2 family quota, deploy the independent entrypoint, size `Standard_B2als_v2`, E4 32-GiB Standard SSD LRS, static Standard IPv4, NSG deny-all inbound, no SSH/RDP ingress, system identity, and operations subnet. Use Azure VM Run Command. Remove VM, disk, NIC, NSG, IP and temporary role assignments after the task and verify deletion.

At each step capture resource ID, region, SKU, network/security settings and tags in the deployment record without recording secret values. Before moving to the next dependency, compare that item with its Bicep module. After the dependency chain exists, run the entrypoint's `what-if` and reconcile every property delta; a portal-created same-name resource is not automatically compliant or safely adopted.

## 6. Cost reference

Use [`azure-cost-estimate.md`](azure-cost-estimate.md) for the operator-reviewed calculator line items. It estimates **$31.9657/month recurring (~$31.97)** and **$35.0407/month total (~$35.04)** including 10 hours of `Standard_B2als_v2`, the full-month 32-GiB E4 disk, and the Standard static IP. This is about $14.96 under the $50 budget before variable/unmodeled costs. Remove the unapproved East Asia transfer assumption from the next calculator revision unless a technical dependency is identified. Remove temporary VM resources after each operation.
