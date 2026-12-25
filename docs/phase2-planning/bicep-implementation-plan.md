# Saturday Scout Bicep Implementation Plan

> **Current naming and subscription update (2026-12-24):** The approved resource group is `rg-gbt-saturdayscout-beta`, compact prefix `gbt-scout`, and the existing $50 budget is `budget-gbt-saturday-scout-monthly`. The reviewed pricing estimate is $31.97 recurring / $35.04 with temporary operations, using `Standard_B2als_v2`. Current provider/SKU/quota and ARM results are recorded below and in the [manual provisioning runbook](manual-azure-provisioning-runbook.md). The temporary VM remains blocked by zero Standard Basv2 family quota. See [resource naming](azure-resource-naming.md) and [cost estimate](azure-cost-estimate.md).

**Phase:** 2, Stage 2A Bicep implementation
**Date:** 2026-12-09
**Status:** Bicep authored and locally reviewed; no Azure resources have been provisioned.

## Approved deployment baseline

Implement one private-beta environment in Central US with three separate Linux App Services (Player, API, Admin) sharing one Linux B1 App Service Plan. Use PostgreSQL Flexible Server 17, Burstable B1ms, 32 GiB, with delegated-subnet private access and public access disabled. Use a temporary Linux VM for explicit database migrations and initial data import. Keep runtime and migration database identities separate. Use modular Bicep and GitHub Actions workload identity federation (OIDC). The monthly target is $50 with budget alerts at $35, $45, and $50. Capacity acceptance target is 15 concurrent beta players.

These are approved architectural decisions. Stage 2A authorized Bicep authoring and local validation only. The operator-reported Azure Pricing Calculator estimate is now reviewed; measurable capacity targets below must still be run after deployment and passed before beta launch.

## Proposed repository structure

```text
infra/
  deploy.bicep                         # subscription scope: create the approved resource group
  main.bicep                           # resource-group scope: deploy foundation resources only
  apps.bicep                           # separate deployment after database roles and secrets exist
  modules/
    app-service-plan.bicep             # shared Linux B1 plan
    web-app.bicep                      # invoked separately for Player, API, and Admin
    network-private.bicep              # VNet, delegated subnets, private DNS and link
    postgres-flexible-private.bicep     # PostgreSQL 17/B1ms/32 GiB, public access disabled
    storage-dp-rings.bicep              # LRS account and separate Player/shared ring containers
    key-vault.bicep                    # Standard vault and RBAC authorization
    monitoring.bicep                   # workspace-based App Insights and diagnostic settings
    app-diagnostics.bicep              # low-volume App Service logs/metrics
    postgres-diagnostics.bicep         # PostgreSQL logs/metrics to workspace
    budget-alert.bicep                # monthly $50 budget and $35/$45/$50 alert thresholds
    github-oidc.bicep                  # federated GitHub Actions deployment identity
  operations/
    migration-vm.bicep                 # independent on-demand VM entrypoint; never called by main.bicep
  README.md                            # operator workflows, prerequisites, and teardown
```

`deploy.bicep` creates only the resource group; `main.bicep` deploys the foundation. `apps.bicep` creates three sites after secure secret/database-role bootstrap, and `operations/migration-vm.bicep` is never referenced by normal infrastructure deployment. Keep subscription-scoped resource-group creation separate from resource-group-scoped modules. No committed parameter file contains credentials or key material. The private PostgreSQL topology is not a selectable alternative. The VM uses an explicitly attached Standard public IP for outbound connectivity, with deny-all inbound and HTTPS-only outbound NSG rules. This port-limited route is not FQDN filtering and must be validated before operations use.

## Module responsibilities and boundaries

| Module | Responsibilities and constraints |
|---|---|
| `network-private` | Create a regional VNet, a dedicated `Microsoft.Web/serverFarms` App Service integration subnet, a distinct `Microsoft.DBforPostgreSQL/flexibleServers` delegated subnet, a separate operations subnet, private DNS zone, and VNet link. Add Microsoft.Storage service endpoints to the app and operations subnets; storage network rules allow only those subnets. Do not create a Private Endpoint or public DB firewall rules. |
| `postgres-flexible-private` | Create PostgreSQL 17 Flexible Server, Burstable B1ms, 32 GiB, approved backup settings, delegated-subnet private access and public access disabled. Preserve the service FQDN for `Ssl Mode=VerifyFull`. Create/configure database identities only through a reviewed secure database operation, not by emitting passwords from Bicep. |
| `app-service-plan` | One Linux Basic B1 plan in Central US shared by three separate sites. |
| `web-app` | Create an independently deployable .NET 10 App Service with system-assigned identity, explicit Production configuration, HTTPS/TLS and SCM settings, health path, WebSockets as required for Blazor, and regional VNet integration. Invoke once per host; do not merge applications. |
| `storage-dp-rings` | Create secure-transfer-only LRS storage with public blob access disabled and separate Player and Admin/API Data Protection containers. |
| `key-vault` | Standard Key Vault with RBAC, soft-delete/purge controls per policy, separate Data Protection wrapping keys, and the Player assertion PEM as a secret provisioned out of band. |
| `apps.bicep` role assignments | Grant each runtime identity only its required database-secret, Blob-container, and wrapping-key access. Only Player may read the RSA private-key secret. API/Admin receive public verification keys only. |
| `operations/migration-vm.bicep` | Create only for an approved migration/import operation. Attach a Standard static public IP for explicit outbound, deny all inbound traffic (no SSH/RDP), and allow outbound TCP 443 only. Use management-plane Run Command. Attach a temporary identity with migration-only DB secret access and narrowly scoped CFBD secret access only during import. Delete VM, OS disk, NIC, NSG, public IP, and role assignments afterward. The separate entry point is not referenced by normal deployment. Egress is port-scoped, not FQDN-scoped. |
| `github-oidc` | Create a GitHub federated credential on a deployment identity with no long-lived client secret. Resource-group role grants require separate, least-privilege bootstrap and are not created by this module. |
| `monitoring` / `budget-alert` | Minimal health and security diagnostics, bounded retention, cost monitoring, and monthly $50 budget alerts at $35/$45/$50. Alerts notify; they do not cap spend. |

## Dependency graph

```mermaid
flowchart TD
  RG[Approved resource group] --> NET[VNet, delegated subnets, private DNS]
  RG --> KV[Key Vault]
  RG --> ST[DP Blob storage]
  NET --> DB[Private PostgreSQL Flexible Server]
  RG --> PLAN[Shared Linux B1 plan]
  PLAN --> APPS[apps.bicep; sites disabled by default]
  NET --> APPS
  DB --> BOOTSTRAP[Secure DB-role and Key Vault secret bootstrap]
  KV --> BOOTSTRAP
  BOOTSTRAP --> APPS
  APPS --> PLAYER[Player App Service]
  APPS --> API[API App Service]
  APPS --> ADMIN[Admin App Service]
  DB --> RBAC[Runtime access assignments]
  KV --> RBAC
  ST --> RBAC
  PLAYER --> RBAC
  API --> RBAC
  ADMIN --> RBAC
  RBAC --> SETTINGS[App settings and secret references]
  SETTINGS --> DEPLOY[OIDC app deployment; SCM network path must be validated]
  NET --> VM[On-demand private operations VM]
  DB --> VM
  KV --> VM
  VM --> EGRESS[Temporary Standard public IP; HTTPS egress only]
  EGRESS --> MIGRATE[Explicit migrations and one-off CFBD import]
```

## Ordered implementation sequence

1. **Preflight and approvals:** verify target subscription, resource providers, Central US quota and availability for Linux B1, .NET 10, PostgreSQL 17/B1ms, naming, VNet address space, and delegated subnet requirements. Attach the saved pricing calculator estimate covering recurring and initial operational costs. Approve measurable 15-user capacity criteria.
2. **Deployment foundation:** establish naming/tags, resource group scope, Bicep lint/build/what-if validation, GitHub OIDC trust, and a least-privilege deployment identity. Keep deployment identity distinct from application managed identities.
3. **Network and database:** deploy VNet, separate delegated subnets, DNS zone/link, then private Flexible Server. Verify PostgreSQL public access is disabled and private DNS returns the private route while preserving the normal FQDN for TLS validation.
4. **Security/data protection:** deploy Storage and Key Vault; provision separate DP wrapping keys and ring containers. Configure system-assigned identities and scoped RBAC. Securely provision the Player private signing key and database credentials out of band; do not place secret values in Bicep parameters, outputs, artifacts, or logs.
5. **Compute:** deploy the one B1 plan and three independent .NET 10 App Services, with VNet integration and explicit Production settings. Confirm proxy topology before setting trusted proxy entries. Set health paths, HTTPS-only, minimum TLS, SCM restrictions, WebSockets, and deployment controls.
6. **Runtime configuration and identity:** after managed identity principal IDs and resource scopes exist, assign only required roles and configure Key Vault references/non-secret app settings. Confirm Player/API assertion issuer, audience, client ID and key IDs match; Admin/API retain their shared DP ring while Player remains isolated.
7. **Database bootstrap operation:** deploy the temporary VM only for the approved task. Use the migration-only database identity to apply reviewed migrations for both `SaturdayScoutDbContext` and `ScoutIdentityDbContext`, with a backup/restore plan. Provision initial administrator through the existing supported CLI and MFA workflow. Use the existing importer for approved initial data. Verify runtime identity is distinct and least-privileged; delete the VM and revoke temporary access.
8. **Application delivery and validation:** build/test .NET and React, deploy each app independently using GitHub Actions OIDC, then perform health, TLS, authentication, MFA, BFF assertion, Data Protection restart, private database, and logging smoke checks. Run the 15-concurrent-player capacity test using approved thresholds.
9. **Operations:** document recovery ownership, backups/restoration, key rotation, alert recipients, cost review, rollback boundaries, and teardown. Never run EF migrations automatically at application startup.

Every infrastructure change should use reviewed Bicep `what-if` output and incremental deployment. Avoid complete-mode deployment until resource ownership and deletion behavior are explicitly established.

## Identity and secret classification

### Safe reviewed parameters

Region, resource names, tags, SKU and storage settings, VNet/subnet CIDRs, public hostnames, exact `AllowedHosts`, API origin, issuer/audience/client identifiers, key IDs, Data Protection application names/Blob URIs/versionless Key Vault key identifiers, diagnostic retention, and budget thresholds may be non-secret parameters. Confirm actual trusted-proxy peers and forwarding limit from deployment observations; do not invent Azure proxy IPs.

### Secure bootstrap only

Never include PostgreSQL passwords/connection strings, RSA private PEM, CFBD API key, initial administrator password, client secrets, SAS tokens, or storage keys in Bicep source/parameters, generated outputs, GitHub artifacts, or command logs. Use Key Vault and managed identity after identity/resource creation. A Key Vault reference in an App Service setting is a reference and must be verified to resolve; it does not itself write a PEM file. API receives the public signing key and permitted key IDs. No API or Admin identity gets private-key secret access.

Database roles must separate application runtime from migration. The migration identity is available only to the temporary operations process; never grant database creation/owner rights to web-app runtime identities. The CFBD secret is available only for the approved one-off import.

## PostgreSQL integration test execution

The baseline skips were API (7), Admin (4), Player (1), and Infrastructure (8). In Stage 2B the full suite ran against a distinct loopback-only PostgreSQL 17 Docker container using a temporary test-only credential: 233 passed, 0 failed, 0 skipped (Admin integration 36, API integration 15, Domain 11, Infrastructure 64, Player 107). GUID-named disposable database fixtures completed without test failures, and the container was removed after the run. The development database was not used. CI repeats the isolated container setup and checks for leftover databases before removal.

For future runs, point `SATURDAY_SCOUT_TEST_ADMIN_CONNECTION` to `postgres` on a dedicated disposable PostgreSQL 17 instance with create/drop rights, and set it only in the test process. Never use `127.0.0.1:55432` / `saturday_scout` or grant CREATEDB to an application runtime identity.
4. The Stage 2B run completed: 233 passed, 0 failed, 0 skipped across all .NET projects. Test fixtures completed without failures and the disposable PostgreSQL container was removed; the existing Development database was not used.
5. CI now provisions a disposable PostgreSQL 17 container scoped to the test job, passes its random test-only administrator connection only to that job, checks for leftover fixture databases, and removes the container.

Never point the destructive test fixture at the development application database.

## Initial beta capacity acceptance criteria

These are initial acceptance targets, not production SLAs and not validated during Bicep authoring. Run after deployment with controlled QA accounts and an isolated league/slate:

| Measure | Target |
|---|---|
| Active players | 15 concurrent for 30 minutes; 25 concurrent for a five-minute peak |
| API read latency | p95 <= 500 ms |
| API write latency | p95 <= 1,000 ms |
| Dashboard load | p95 <= 2 seconds |
| HTTP 5xx | < 0.5% |
| Valid pick submissions | Zero failures; zero lost or duplicate submissions |
| App Service CPU / memory | Sustained CPU < 70%; sustained memory < 80% |
| PostgreSQL CPU / connections | Sustained CPU < 70%; connection use < 70% of available connections |
| PostgreSQL CPU credits | No exhaustion during test |
| Application restarts | Zero unexpected restarts |

Capture per-app/plan CPU and memory, API/dashboard latency, HTTP status rates, PostgreSQL CPU/connection/credit metrics, and application restart and circuit behavior. A failed target blocks beta acceptance until the cause is resolved or the architecture is explicitly revised.

## Deployment gates and decision register

| Classification | Item |
|---|---|
| Approved | Central US, one private-beta environment, shared Linux B1 plan, three separate apps, PostgreSQL 17 B1ms/32 GiB, delegated-subnet private networking, no public DB access, temporary Linux VM for migrations/import, distinct runtime and migration database identities, modular Bicep, GitHub Actions OIDC, $50 monthly target with $35/$45/$50 alerts, 15 concurrent beta players. |
| Verified application requirements | .NET 10; same-origin Player React/BFF; RS256 Player-to-API assertion; Identity/MFA; distinct Player and shared Admin/API Data Protection rings; PostgreSQL `VerifyFull`; `/health/live` and `/health/ready`; no application startup migrations. |
| Remaining approval gates | Temporary `Standard_B2als_v2` VM is blocked by zero Standard Basv2 family quota; resolve through an approved action before migrations/import. B1 App Service is 0/1 and provider-level validation/what-if succeeds. Required providers and derived global names are verified. Remaining later gates: GitHub OIDC deployment-role bootstrap, SCM deployment network path, App Service ingress/proxy and VM Run Command egress validation, separate provisioning authorization, and post-deployment capacity testing. PostgreSQL B1ms quota is sufficient in the current snapshot; live capacity remains a deployment-time check. The operator-reviewed estimate is $31.9657 recurring and $35.0407 including temporary operations. |
| Documentation follow-up | `docs/database.md` and `docs/deployment.md` consistently specify private delegated-subnet access and prohibit public PostgreSQL firewall rules. |
| Risks | Shared B1 CPU/memory contention; delegated subnet/DNS errors; no public recovery route to DB; temporary VM Internet HTTPS is not FQDN-filtered; temporary VM/IP/role cleanup; first-month VM/disk/IP/egress/monitoring cost; deployment identity RBAC bootstrap; SCM deployment path; App Service proxy behavior. |

## Stage 2A implementation recommendation

Final read-only preflight on 2026-12-24 found the subscription enabled, the approved resource group present and empty, the reviewed budget present, and all required resource providers registered. PostgreSQL 17/B1ms/32 GiB is listed; quota is 0/384 regional cores and 0/40 Burstable family. Microsoft.Web B1 quota is 0/1 and full foundation validation/what-if passes, despite its separate `Total Regional VMs` wildcard being zero. Standard_B2als_v2 has no SKU restriction, but Compute quota is 0/10 total regional vCPUs and 0 for Standard Basv2 family, blocking the two-vCPU temporary VM. Standard IPv4 quota is 0/20. Foundation what-if predicts 23 creates only; suffix-derived Storage, Key Vault, PostgreSQL and App Service names were checked available. Budget what-if shows no budget changes and only a resource-group tag delta. **GO to begin core foundation provisioning once explicitly authorized; NO-GO for deploying the migration VM or running database migrations/import until its family quota is resolved.**

**Readiness:** The intended subscription is enabled and confirmed. Stage 3 provisioning is not yet authorized: revalidate providers/SKUs/quotas/names, complete OIDC and deployment-path bootstrap, close database/key initialization planning, and obtain explicit provisioning authorization. Capacity tests await deployment. No Azure resources were provisioned by this work.
