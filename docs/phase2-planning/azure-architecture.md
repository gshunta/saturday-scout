# Saturday Scout Azure Beta Architecture

> **Current naming and subscription update (2026-12-24):** The approved resource group is `rg-gbt-saturdayscout-beta`, compact prefix `gbt-scout`; the required providers are registered and the existing $50 budget is `budget-gbt-saturday-scout-monthly`. The operator-reviewed estimate is $31.97 recurring / $35.04 including temporary operations resources, using `Standard_B2als_v2`. Current quota and ARM results are recorded below and in the [manual provisioning runbook](manual-azure-provisioning-runbook.md). The temporary VM is currently blocked by zero Standard Basv2 family quota. See the [resource inventory](azure-resource-naming.md) and [cost estimate](azure-cost-estimate.md).

**Phase:** 2, Stage 1C — approved architecture reconciliation
**Decisions reconciled:** 2026-12-06
**Status:** Approved architecture reconciled; Stage 2A Bicep authored and locally validated. No Azure resources are provisioned.

## Executive recommendation

Use one private-beta environment in Central US: three separate Linux App Services (Player, API, Admin) on one shared Linux Basic B1 plan, PostgreSQL Flexible Server 17 B1ms with 32 GiB storage, a Storage account for Data Protection rings, and Key Vault. Keep Player, `/auth`, `/bff`, and React same-origin. Keep API and Admin as distinct hosts. Preserve managed identities, RS256 assertions, Identity/MFA, UTC storage, `VerifyFull`, and the application's production validation.

The approved database network is **private access using Flexible Server VNet injection into a dedicated delegated PostgreSQL subnet**, with App Service regional VNet integration through a separate `Microsoft.Web/serverFarms` subnet and private DNS. PostgreSQL public access is disabled. Do not implement public-firewall or Private Endpoint alternatives for this beta unless a technical blocker is established and brought back for approval.

Database migrations and initial CFBD data import are intended to run on a temporary Linux VM in the VNet. The VM attaches a Standard static public IP for explicit outbound connectivity; its NSG denies all inbound traffic, including SSH/RDP, and permits outbound TCP 443 only. The operator uses the Azure management-plane Run Command path. The VM receives temporary managed identity permissions for the migration DB secret and, only for an approved import, the CFBD secret. NSG HTTPS egress is protocol-scoped, not FQDN-scoped, so this short-lived VM can reach public HTTPS destinations; the exposure and cost are limited by task duration and cleanup. Run Command also depends on Azure VM Agent/platform connectivity and outbound HTTPS to Azure public endpoints. Validate that on the provisioned VM before using it. Delete the VM, NIC, NSG, public IP, OS disk and temporary role assignments after the task. No automatic startup migrations or persistent worker are introduced.

The $50/month target is a budget objective, not a spend cap. The operator reports the Central US Azure Pricing Calculator estimate is reviewed at about $31.97 recurring and $35.04 including temporary operations. The B1 plan is shared by three apps. The initial beta capacity target and measurable acceptance criteria are recorded below; they are test targets, not production SLAs or validated results.

## Verified repository requirements

### Hosting and runtime

- The three hosts target `net10.0`; the repository pins SDK `10.0.400` in `global.json`.
- Player serves Vite output at `/react/` and same-origin `/auth` and `/bff`. The production React build must run before Player publish so assets exist under Player `wwwroot/react`.
- Player and Admin also use Blazor Interactive Server. On Linux App Service, Microsoft documents WebSocket support as enabled/platform-supported; validate live SignalR circuits on the selected plan. The API has no interactive UI.
- All three are independent ASP.NET Core processes/sites. They may share an App Service plan, but the plan's CPU and memory are shared by its apps. Linux B1 is listed as 1 core, 1.75 GB RAM, 10 GB storage.
- Stage 1A deployment documentation uses the built-in `DOTNETCORE:10.0` runtime and says to check `az webapp list-runtimes --os linux` before provisioning. Current availability and Central US quota must be checked in the target subscription.
- Keep `Always On` enabled; it reduces idle unloads but is not a cold-start or uptime guarantee. App Service Health Check should use `/health/ready`; both `/health/live` and `/health/ready` are anonymous and return minimal responses.
- Configure HTTPS Only, minimum TLS 1.2 for the app and SCM, disable unused FTP/remote debugging and SCM basic authentication when federated CI is established. Platform HTTPS settings do not replace application HSTS/redirect behavior.

### PostgreSQL and schema

- PostgreSQL major version is 17. Application connectivity is via Npgsql and `SATURDAY_SCOUT_DB_CONNECTION`, port 5432, and database FQDN.
- Production startup requires a parseable connection string with `Ssl Mode=VerifyFull`, rejects `Trust Server Certificate`, and does not open a database connection merely to validate settings.
- Two EF Core contexts have distinct migration histories: `SaturdayScoutDbContext` and `ScoutIdentityDbContext`. Run both explicit migrations after database creation and before deploying code dependent on them. There is no startup migration.
- `VerifyFull` requires the server hostname to remain the service FQDN and DNS (including private DNS) to resolve that name to the intended endpoint. Do not replace the hostname in the connection string with a raw private IP.
- A fresh database will not have the local development game's/team dataset. Initial season data requires an explicit, reviewed import operation.

### Application and security dependencies

- Player is the only host that needs the RSA private assertion key. It reads `ApiAssertion__PrivateKeyPem` from an App Service Key Vault reference and requires RSA private signing material (minimum 3072 bits). API receives public key PEMs and allowed key IDs only. Issuer, audience, client ID, key ID and lifetime constraints must agree.
- API must trust a public key before Player starts signing with its corresponding private key. Keep old/new API public keys overlapped during controlled rotation.
- Data Protection rings: Player application name `SaturdayScout.Player.v1`, separate Blob/key; Admin and API application name `SaturdayScout.SharedIdentity.v1`, shared Blob/key. App Services use system-assigned identities. Player must not read the shared Admin/API ring; API/Admin must not read the Player ring.
- Grant `Storage Blob Data Contributor` at the relevant container only; grant `Key Vault Crypto User` to the relevant wrapping key only. The vault must use Azure RBAC. Grant `Key Vault Secrets User` on the Player private-key secret only to Player. API/Admin do not receive that role.
- Database connection secret should be a Key Vault reference in each app setting. Do not put passwords, private PEMs, SAS tokens, storage account keys, or client secrets in Bicep parameter files or deployment artifacts.
- `ASPNETCORE_ENVIRONMENT=Production` must be explicit; avoid conflicting `DOTNET_ENVIRONMENT`. Hosted Development/Testing behavior is rejected by the App Service environment guard.
- Production needs exact `AllowedHosts` per app. Existing appsettings use wildcard values; override them at deployment.
- Admin requires `SATURDAY_SCOUT_PUBLIC_ORIGIN` and enforces SystemAdministrator MFA. Player and Admin cookies are separate, secure, host-only and HttpOnly; retain current Identity settings.
- Trusted forwarded headers are disabled by default. If App Service's ingress requires forwarded headers, configure only confirmed trusted peer addresses/networks and forwarding depth. Do not assume database outbound IPs identify inbound proxy peers. Stage the deployment and test protocol redirects and IP-partitioned rate limiting before enabling this.
- API OpenAPI is mapped only in Development. Do not expose it in Production unless a later, explicit publication design authorizes it.
- The CFBD key is needed by the standalone importer only (`CFBD_API_KEY`), not by Player/API/Admin runtime. Do not add a permanently running worker for current requirements.

### Configuration inventory

Names below are verified from source/deployment documentation; values must be environment-specific and never placed in source. `SATURDAY_SCOUT_DEV_*`, `X-Dev-Subject`, development QA provisioning, and ambiguous-write settings are prohibited in Azure Production.

| Scope | Settings |
|---|---|
| All three web apps | `ASPNETCORE_ENVIRONMENT`, `AllowedHosts`, `SATURDAY_SCOUT_DB_CONNECTION`, `SATURDAY_SCOUT_DP_PROVIDER`, `SATURDAY_SCOUT_DP_KEY_BLOB_URI`, `SATURDAY_SCOUT_DP_KEY_VAULT_KEY_ID`, `SATURDAY_SCOUT_DP_APPLICATION_NAME`, optional `Health__DatabaseTimeoutSeconds`, and `TrustedReverseProxy__Enabled` / `ForwardLimit` / `KnownProxies__N` / `KnownNetworks__N` only after proxy validation |
| Player | `Player__ApiOrigin`; `ApiAssertion__Issuer`, `Audience`, `ClientId`, `KeyId`, `PrivateKeyPem`, `TokenLifetimeSeconds` |
| API | `PlayerAssertions__Issuer`, `Audience`, `AuthorizedClientId`, `MaximumLifetimeSeconds`, `PublicKeys__N__KeyId`, `PublicKeys__N__PublicKeyPem` |
| Admin | `SATURDAY_SCOUT_PUBLIC_ORIGIN` |
| Import runner only | `SATURDAY_SCOUT_DB_CONNECTION`, `CFBD_API_KEY`; explicit live-import approval setting only for a deliberately approved live import |

## PostgreSQL network alternatives

### Approved — Private access using delegated subnet

**Shape:** Create a regional VNet; dedicate one subnet to PostgreSQL and delegate it to `Microsoft.DBforPostgreSQL/flexibleServers`; reserve a separate, appropriately sized subnet delegated to `Microsoft.Web/serverFarms` for App Service regional VNet integration. Link/configure the PostgreSQL private DNS zone (Azure's Flexible Server private-access zone pattern) to the VNet. Set PostgreSQL public access disabled. App Service B1 supports regional VNet integration according to current Microsoft documentation. Use the normal PostgreSQL FQDN and VerifyFull; DNS must resolve privately from the integrated apps.

**Tradeoffs:** No public database endpoint. No Private Endpoint object is required for this model. Private DNS and address-space planning become critical. The delegated DB subnet is reserved for PostgreSQL and is not interchangeable with the App Service integration subnet. App Service regional VNet integration is available at Basic or above and has no separate VNet integration hourly line item, but the subnet/VNet and DNS are lifecycle-managed resources. App and database must be in compatible regions. Private deployment makes the migration/import execution path a first-class requirement.

The PostgreSQL server is created in a subnet delegated to `Microsoft.DBforPostgreSQL/flexibleServers`; the App Service plan integrates through a different subnet delegated to `Microsoft.Web/serverFarms`. The private DNS zone is linked to the VNet and the database's normal FQDN is retained for TLS hostname verification. Public network access remains disabled. Do not add a Private Endpoint for this architecture.

Microsoft's current networking documentation distinguishes public access by IP allowlists from private access by VNet integration, and says private access has no public endpoint. [Flexible Server firewall/networking](https://learn.microsoft.com/en-us/azure/postgresql/security/security-firewall-rules), [private access](https://learn.microsoft.com/en-us/azure/postgresql/network/concepts-networking-private), [Private Link support](https://learn.microsoft.com/en-us/azure/postgresql/network/concepts-networking-private-link). App Service regional VNet integration requires Basic or higher and supports private endpoint destinations. [App Service VNet integration](https://learn.microsoft.com/en-us/azure/app-service/overview-vnet-integration).

## Secure operational workflows

### Migrations

Never apply EF migrations at web-host startup. Generate and review migration artifacts in CI; back up first; apply each context's migration from the approved temporary Linux VM with a least-privileged **migration-only database identity**. The VM uses private DNS and VNet routing to the server and `Ssl Mode=VerifyFull`. Runtime Player/API/Admin connection settings use a separate runtime database identity with only required application privileges. The migration credential is never placed in app settings. Terminate/delete the VM after migration/import and validation; do not leave a public IP, inbound SSH rule, or permanent VM behind.

### Initial admin and game data

Create the initial SystemAdministrator via the existing supported `bootstrap-admin` CLI in a controlled operator session, with secure interactive credential input and MFA enrollment. Do not seed a password or admin record in Bicep or at web startup. After MFA and access verification, create the private league and commissioner through existing Admin services. Import the required teams/games using the existing importer as a one-off, explicit operation on the temporary VM. Give the VM's temporary managed identity read access to the CFBD secret only as needed; never place `CFBD_API_KEY` in Bicep parameters, VM image, or logs. Record the imported season/week and API usage. Do not combine these operator-data workflows with routine infrastructure deployment.

### PostgreSQL integration test execution

The baseline had 20 skips: API (7), Admin (4), Player (1), and Infrastructure (8). In Stage 2B they were executed against an isolated, loopback-bound PostgreSQL 17 Docker container with a temporary test-only administrator credential. The full .NET suite reported 233 passed, 0 failed, and 0 skipped (Admin integration 36, API integration 15, Domain 11, Infrastructure 64, Player 107). Fixtures created GUID-named disposable databases and completed cleanup without test failures; the test container was then removed. The existing Development database and records were not used. The CI workflow now provisions its own PostgreSQL 17 container and checks for leftover fixture databases before container removal.

For future execution, configure `SATURDAY_SCOUT_TEST_ADMIN_CONNECTION` only in the test process, pointing to `postgres` on a dedicated disposable PostgreSQL 17 instance. The role must create/drop databases. Never grant CREATEDB to an application runtime role or reuse Development, beta, or Production databases.

## Initial beta capacity acceptance criteria

Test after deployment with one shared B1 plan and the approved private beta workload. These are initial acceptance targets, not production SLAs; no capacity test has been run as part of Bicep authoring.

| Measure | Acceptance target |
|---|---|
| Sustained active players | 15 concurrent active players for 30 minutes |
| Peak active players | 25 concurrent active players for five minutes |
| API reads | p95 response time <= 500 ms |
| API writes | p95 response time <= 1,000 ms |
| Dashboard | p95 load time <= 2 seconds |
| HTTP 5xx | Error rate < 0.5% |
| Valid pick submissions | Zero failed valid submissions |
| Pick integrity | Zero lost or duplicate submissions |
| App Service CPU | Sustained utilization < 70% |
| App Service memory | Sustained utilization < 80% |
| PostgreSQL CPU | Sustained utilization < 70% |
| PostgreSQL connections | < 70% of available connections |
| PostgreSQL CPU credits | No exhaustion during the test |
| Application restarts | Zero unexpected restarts |

Use an isolated QA league/slate and controlled test accounts. Measure plan and per-app CPU/memory, endpoint latency, successful/failed requests, 5xx/429, PostgreSQL CPU/connections/credits, and interactive circuit behavior. Cover warm steady state, the 25-user peak, and recovery after an app restart. Do not use production or beta-player picks for load generation. If any target fails, pause beta acceptance and investigate or resize; do not weaken authentication, database isolation, or data protection.

## Phase 2 decision register

| Class | Item |
|---|---|
| Verified requirement | .NET 10 hosts; React packaged into Player; PostgreSQL 17; explicit migrations for both contexts; `VerifyFull`; same-origin BFF; RS256; MFA; durable separate/shared DP rings; health endpoints. |
| Approved architecture | Central US; one beta environment; shared Linux B1 plan; three separate apps; PostgreSQL 17 B1ms / 32 GiB; delegated private DB subnet; no public DB access; temporary Linux VM for migrations/import; separate runtime/migration DB identities; modular Bicep; GitHub Actions OIDC; monthly $50 target with alerts at $35/$45/$50; 15 concurrent beta players. |
| Remaining approval gates | Temporary `Standard_B2als_v2` VM is blocked by zero Standard Basv2 family quota; resolve through an approved action before migrations/import. B1 App Service is 0/1 and ARM validation/what-if succeeds for the one-plan shape. Required providers and derived global names are verified. Remaining later gates: GitHub OIDC/RBAC bootstrap, SCM deployment path, trusted ingress/proxy and Run Command egress validation, database/key initialization, and separate provisioning authorization. PostgreSQL quota is sufficient in this snapshot but live capacity remains unverified. |
| Documentation correction | `docs/database.md` and `docs/deployment.md` now consistently specify private delegated-subnet access and explicitly forbid public database firewall rules. |
| Risk | B1 shared resource contention; private DNS/subnet mistakes; temporary VM's outbound Internet HTTPS is not FQDN-filtered; public IP/VM and secret-role cleanup must be verified; SCM deployment path and proxy trust must be proven; fresh DB lacks imported schedules; VM, IP, disk and egress affect first-month cost. |
| Acceptance | All 20 PG-dependent tests run on isolated PG 17; explicit migrations for both contexts succeed; runtime and migration identities are distinct and verified; private DNS/TLS and public-access-disabled checks pass; cookie/MFA/RS256 smoke tests pass; health checks pass; 15-player sustained and 25-player peak tests meet the numeric targets above; saved estimate is within $50 target or revised budget is approved. |

## Stage 2A reconciliation status and deployment gates

The approved capacity targets are planning thresholds; no capacity test has run. Read-only Azure checks on 2026-12-24 found the subscription enabled and the approved resource group present but empty. PostgreSQL 17/B1ms/32 GiB appears in Central US metadata; quota reports 0/384 regional cores and 0/40 Burstable family, sufficient for one B1ms at query time. Microsoft.Web B1 VMs are 0/1; full validation and foundation what-if passed. Its separate `Total Regional VMs` wildcard entry is 0 but did not block the one-B1 plan. Microsoft.Compute VM quota reports 0/10 regional vCPUs and 0 Standard Basv2 family vCPUs, blocking the approved two-vCPU B2als_v2 temporary VM. Required providers are registered. Foundation what-if predicts 23 creates only; suffix `nbeykbcn5q4mc` was derived and all six global names were reported available. Budget what-if found no budget changes and only RG tag deltas. The reviewed $31.9657/$35.0407 estimate and fixed RG are recorded in current planning documents. Core provisioning can begin after explicit authorization; migration/import waits on the VM quota. Other gates include GitHub OIDC role bootstrap, SCM and proxy path validation, secure DB/key initialization, and post-deployment capacity tests. The 20 PostgreSQL-backed tests passed locally on isolated PostgreSQL 17; preserve this result in CI. `docs/deployment.md` specifies private database connectivity.
