# Saturday Scout infrastructure authoring

This folder contains Stage 2A Bicep source only. No resource deployment is authorized by this milestone. The approved design and gates are in `docs/phase2-planning/`.

## Entry points

- `deploy.bicep` (subscription scope) creates or manages `rg-gbt-saturdayscout-beta` and manages the already-existing `$50` subscription budget named `budget-gbt-saturday-scout-monthly`. This exact name is set in the parameter template; review `what-if` to ensure the existing budget is updated rather than duplicated or unintentionally altered.
- `main.bicep` (resource-group scope; the resource group must already exist) deploys foundation resources: VNet/subnets/private DNS, private PostgreSQL, Storage, Key Vault/DP wrapping keys, shared App Service plan, monitoring, and GitHub OIDC identity. The Storage account allows only the app and operations subnets through service endpoints; the `ops-artifacts` container is private and the temporary migration VM receives reader access. GitHub has no Blob data role; manual artifact uploads require a separately approved temporary operator role and Storage firewall rule.
- `apps.bicep` is a separate resource-group deployment after DB roles and required Key Vault secrets exist. It deploys Player/API/Admin as distinct App Services and grants per-container, per-key, and per-secret runtime permissions. It defaults to disabled sites so identities/RBAC/reference resolution can be checked before a later update enables traffic. SCM is denied by default; configure a reviewed deployment path before using it.
- `operations/migration-vm.bicep` is an independent, on-demand deployment. It attaches a Standard static public IP for explicit outbound only; its NSG denies all inbound traffic and limits database egress to TCP 5432 on the PostgreSQL subnet plus HTTPS to approved service tags. Internet HTTPS is not FQDN-filtered. It is not referenced by either recurring entry point. Deploy it only for a specifically approved migration/import operation and delete the VM, disk, NIC, NSG, IP, and temporary role assignments afterward. The full operator procedure is in `docs/phase2-planning/stage-3-deployment-runbook.md`.

## Local validation (no Azure login or deployment)

With the Bicep CLI installed:

```bash
az bicep version
az bicep build --file infra/deploy.bicep --stdout > /dev/null
az bicep build --file infra/main.bicep --stdout > /dev/null
az bicep build --file infra/apps.bicep --stdout > /dev/null
az bicep build --file infra/operations/migration-vm.bicep --stdout > /dev/null
```

Template compilation/analyzer diagnostics do not verify subscription permissions, network reachability, Key Vault references, or actual deployment behavior. Read-only preflight on 2026-12-24: subscription is Enabled; the approved RG exists and is empty; all required providers are registered. PostgreSQL 17/B1ms/32 GiB is listed in Central US with quota `cores` 0/384 and Burstable family 0/40. Linux B1 App Service quota is 0/1; full foundation validation and what-if pass for one B1 plan (the separate `Total Regional VMs` wildcard is 0 but did not block it). The approved temporary B2als_v2 VM is blocked by Standard Basv2 family quota 0; overall regional VM vCPU quota is 10. Standard IPv4 quota is 0/20. Foundation what-if predicts 23 creates only and exposes the deterministic suffix; global names were checked available. Budget what-if has no budget delta and only RG tag deltas. Core provisioning may begin only after separate authorization; migration VM/migrations remain gated on VM family quota.

## Deployment parameter inventory (no values supplied here)

Environment-specific `.bicepparam` templates are included under `infra/parameters/`. They read environment-specific values at Bicep build/deployment time and contain no credential values. Use a protected local process environment for secure values; never pass secrets on a shell command line or store them in GitHub artifacts.

| Entry point | Required/configurable inputs | Sensitive handling |
|---|---|---|
| `deploy.bicep` | Fixed `resourceGroupName`, exact existing `budgetName`, budget start/end dates and alert recipients; location is constrained to `centralus` | No secrets. Budget dates and alerts must match the existing budget. `beta-resource-group.bicepparam` reads dates from `SATURDAY_SCOUT_BUDGET_START_DATE` and `SATURDAY_SCOUT_BUDGET_END_DATE`; review subscription-scope what-if. |
| `main.bicep` | PostgreSQL administrator login, VNet/subnet CIDRs, GitHub OIDC repository subject and deployment identity name | `postgresAdministratorPassword` is a Bicep secure parameter and must be provided through a protected deployment input; do not put it in a tracked parameter file or echoed CLI argument. This bootstrap password is not an application runtime credential. |
| `apps.bicep` | Foundation output IDs/names; app names are derived; exact Player/API/Admin `AllowedHosts`, public origins and API origin; API public verification PEM and key ID; issuer/audience/client IDs; runtime DB secret URI; Player version-pinned signing secret URI; Player/shared DP Blob URIs; SCM restrictions; confirmed trusted-proxy settings; `appsEnabled` | Public key PEM is not private but should still be managed as approved config. Secret URIs are references, not secret values. Private RSA PEM and DB connection strings must already exist in Key Vault and are never parameters. |
| `operations/migration-vm.bicep` | Temporary VM name (environment input), approved `Standard_B2als_v2` size, operations subnet ID, Key Vault name, operator username and SSH public key, tags; `enableCfbdSecretAccess` only for an approved import | SSH public key is not a private credential. The VM accesses the migration DB secret with its temporary system identity. No SSH private key or CFBD key is supplied to Bicep. |

`main.bicep` also requires a target resource group deployment context; `deploy.bicep` is subscription scope. Its GitHub federated subject default matches the workflow's protected `azure-beta` GitHub Environment: `repo:gshunta/saturday-scout:environment:azure-beta`. The GitHub Environment still needs to be configured to allow `main` and require approval, and an authorized bootstrap operator must separately grant the deployment identity narrowly scoped Azure roles. The 2026-12-24 read-only preflight found required providers registered, the Linux B1 quota at 0/1, and successful foundation validation/what-if. The approved `Standard_B2als_v2` SKU is listed without SKU restrictions, but the subscription's Standard Basv2 family quota is 0 and blocks the temporary VM. Recheck quota and capacity before any future VM deployment. The resource group is fixed as `rg-gbt-saturdayscout-beta`; derived global resource names are documented in `azure-resource-naming.md`. The GitHub runner-to-SCM route is unresolved: SCM is denied by default until a reviewed and tested deployment path is approved. See the runbook's Stage 2C record for historical checks, policy findings, and ARM validation scope.

Templates: `beta-resource-group.bicepparam`, `beta-foundation.bicepparam`, `beta-apps.bicepparam`, and `beta-migration-vm.bicepparam`. The foundation default `10.42.0.0/16` address space must be checked for overlap before deployment. Sites default disabled and trusted proxy forwarding defaults off until the actual ingress path is verified.

## Safe deployment sequencing (for a later authorized stage)

1. Configure the protected `azure-beta` GitHub Environment (allowed branch `main`, required reviewer), verify the workflow's environment-subject federation, and bootstrap a least-privileged deployment identity role. Do not grant subscription Owner merely to make deployment succeed.
2. Deploy the resource group and `main.bicep` foundation using secure parameter input. The PostgreSQL server administrator password is a required secure parameter and must not be supplied from a tracked parameter file or echoed command line.
3. Through the private operations path, initialize distinct PostgreSQL runtime and migration logins and their grants. Store the runtime and migration connection strings as separate Key Vault secrets. Provision the Player RSA private PEM secret and CFBD API key out of band. The PEM secret reference is version-pinned for controlled rotation.
4. Deploy `apps.bicep` with its default `appsEnabled=false` only after required secret names/versions and database roles exist. Confirm Key Vault reference resolution and managed-identity RBAC; then redeploy with `appsEnabled=true`. API receives only the public RSA verification key.
5. When needed and only after the Standard Basv2 family quota blocker is resolved, deploy the temporary `Standard_B2als_v2` VM from its independent entry point for about 10 hours/month, following the reviewed estimate. It attaches a Standard static public IP for explicit outbound; an NSG denies all inbound traffic (no SSH/RDP) and permits only approved outbound flows. Use Azure VM Run Command. The operations subnet disables default outbound. Outbound HTTPS is required for Azure Run Command, Key Vault, package repositories, and CFBD; the Internet:443 rule is protocol-scoped rather than FQDN-scoped. `enableCfbdSecretAccess` defaults false and should be true only for an approved import. Delete the VM, E4 disk, NIC, NSG, public IP, and temporary role assignments after the operation.
6. Review `what-if` for each deployment and use incremental mode. Never run EF migrations at application startup.

## Required post-provisioning work

- Provision PostgreSQL runtime/migration roles and Key Vault secret values out of band; Bicep intentionally does not create credentials or database users.
- Configure exact `AllowedHosts`, public origins, API origins, public key PEM/key ID, and app settings from the approved environment parameters.
- Verify actual App Service ingress proxy behavior before enabling forwarded-header processing. Do not trust arbitrary forwarded headers or invent proxy address ranges.
- VNet integration is outbound connectivity only. Player, API, Admin, and SCM ingress are not made private by joining the VNet. Public web app ingress remains enabled for invited beta access; Admin MFA remains enforced by the application. SCM/Kudu is denied by default until a deployment mechanism is validated.
- The temporary VM now has an explicit Standard public IP and NSG egress rule for TCP 443. This permits HTTPS to public endpoints without FQDN filtering, so the VM must be short-lived, receive only temporary identity access, and be deleted after the operation. The Azure VM Agent also requires platform connectivity; do not block agent/WireServer communication inside the guest. Validate Run Command connectivity after provisioning.
- Confirm the GitHub OIDC deployment identity's federated subject `repo:gshunta/saturday-scout:environment:azure-beta` and least-privilege role assignment. The workflow uses the protected `azure-beta` GitHub Environment; configure that environment to allow only `main` and require approval. The Bicep subject default and workflow now match; no cloud identity or role assignment has been created.
- Validate storage service-endpoint access from the integrated apps; the Storage account denies other network paths and anonymous Blob access.
- The pricing estimate is reviewed at about $31.97 recurring / $35.04 including temporary operations resources, and the $50 budget name is confirmed. The 2026-12-24 preflight reconfirmed B1 0/1, PostgreSQL 17/B1ms metadata and quota, registered providers, available global names, and foundation what-if. The temporary VM remains blocked by zero Standard Basv2 family quota. The 20 PostgreSQL integration tests passed against isolated PostgreSQL 17. Repeat `what-if` for each entry point after dependencies exist; complete post-deployment smoke tests and capacity acceptance before beta launch.

The `.bicepparam` templates contain no password, private key, connection string, CFBD key, or sample secret. Use the documented process-environment pattern and secure deployment input channel when implementation is authorized.

## GBT naming and manual provisioning

The approved resource group is `rg-gbt-saturdayscout-beta`; the compact prefix is `gbt-scout`. See [`docs/phase2-planning/azure-resource-naming.md`](../docs/phase2-planning/azure-resource-naming.md) for the complete inventory, deterministic suffix calculation, and adoption cautions. Follow [`docs/phase2-planning/manual-azure-provisioning-runbook.md`](../docs/phase2-planning/manual-azure-provisioning-runbook.md) for portal-first manual provisioning. The Bicep templates remain desired state; use a reviewed `what-if` before any later Bicep deployment so existing manually-created resources are adopted by exact name and unexpected updates/replacements are caught.

The subscription budget is not deployed by `main.bicep`. `deploy.bicep` is subscription-scoped and targets the operator-confirmed existing budget name `budget-gbt-saturday-scout-monthly`. The saved $50 budget remains independently managed; review what-if for period/threshold updates and never deploy under another name.
