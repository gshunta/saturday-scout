# Local PostgreSQL and migrations

The database runs in PostgreSQL 17 with a named Docker volume. Compose binds only to localhost. Set a local password in your shell; do not put it in a tracked file. The current Saturday Scout development container is published on localhost port **55432** (port 5432 is used by another local PostgreSQL container). Set the same port in `SATURDAY_SCOUT_DB_PORT` and `SATURDAY_SCOUT_DB_CONNECTION`; verify the active mapping with `docker compose ps` if you change it.

```bash
export SATURDAY_SCOUT_DB_PASSWORD='choose-a-local-password'
export SATURDAY_SCOUT_DB_PORT=55432
export SATURDAY_SCOUT_DB_CONNECTION="Host=127.0.0.1;Port=${SATURDAY_SCOUT_DB_PORT};Database=saturday_scout;Username=saturday_scout;Password=${SATURDAY_SCOUT_DB_PASSWORD}"
docker compose up -d postgres
docker compose ps
dotnet tool restore
dotnet build -m:1 /nodeReuse:false
dotnet ef database update --no-build --project src/SaturdayScout.Infrastructure --startup-project src/SaturdayScout.Api
```

The design-time factory reads `SATURDAY_SCOUT_DB_CONNECTION`. It does not contain a fallback password. The application does not auto-create or auto-migrate the database. Apply migrations as an explicit deployment step.

To add a future schema migration:

```bash
dotnet build -m:1 /nodeReuse:false
dotnet ef migrations add MigrationName --no-build --project src/SaturdayScout.Infrastructure --startup-project src/SaturdayScout.Api --output-dir Persistence/Migrations
dotnet ef migrations script --no-build --idempotent --project src/SaturdayScout.Infrastructure --startup-project src/SaturdayScout.Api
```

The `InitialCreate` migration includes restrictive foreign keys, uniqueness for provider IDs and league/slate/sheet/pick identities, rank and display-order checks, and a final-score check. `PickSheet.Version` is an optimistic concurrency token; callers must update it through domain methods and handle `DbUpdateConcurrencyException` during saves. Domain rules such as matching a picked team to a game's two teams still require application validation.

For the disposable integration test, set an admin connection that can create and drop databases. The test makes a randomly named database, applies migrations twice, verifies constraints, and drops it in `finally`.

```bash
export SATURDAY_SCOUT_TEST_ADMIN_CONNECTION="Host=127.0.0.1;Port=${SATURDAY_SCOUT_DB_PORT};Database=postgres;Username=saturday_scout;Password=${SATURDAY_SCOUT_DB_PASSWORD}"
dotnet test -m:1 /nodeReuse:false
```

Without `SATURDAY_SCOUT_TEST_ADMIN_CONNECTION`, the database integration test is reported as skipped. For full test guidance, use a dedicated disposable PostgreSQL 17 instance; never point the test administrator connection at the Development application database.

## Azure production database

**Status: approved architecture; planning only. No Azure resources have been provisioned.** Saturday Scout retains PostgreSQL because application services use PostgreSQL-specific concurrency, locking, and error handling. The production design is documented in [the Phase 2 architecture plan](phase2-planning/azure-architecture.md) and [cost estimate](phase2-planning/azure-cost-estimate.md).

### Approved production configuration

- Azure Database for PostgreSQL Flexible Server 17, Burstable `Standard_B1ms`, initially 32 GiB, with the approved backup policy and no HA in the beta estimate.
- Private access through a PostgreSQL delegated subnet, separate from the App Service VNet integration subnet. PostgreSQL public access remains disabled. **Do not add public firewall rules or a temporary operator public-IP exception.** VNet integration provides the app's outbound route to the database; it does not make the App Service's inbound web endpoint private.
- Preserve the PostgreSQL service FQDN in `SATURDAY_SCOUT_DB_CONNECTION` and use `Ssl Mode=VerifyFull`. Private DNS must resolve that FQDN to the intended private address; do not replace it with an IP.
- Deliver the runtime connection string through a Key Vault reference. Runtime application database identity is separate from the migration identity; neither password belongs in source control or Bicep parameter files.
- Apply migrations explicitly from the temporary Linux VM deployed into the VNet for the approved operation. Use a migration-only database identity, take and verify a backup first, apply migrations for both `SaturdayScoutDbContext` and `ScoutIdentityDbContext`, and record the resulting migration IDs. Do not run migrations on application startup.
- Delete the temporary VM, NIC, NSG, Standard public IP, OS disk, and temporary identity/secret access after migration or import verification. The public IP provides explicit outbound connectivity only: the NSG denies every inbound connection, with no public SSH/RDP rule. The VM is not part of recurring infrastructure deployment.

The 32 GiB storage, B1ms compute, network, DNS, VM run hours, backups, and shared App Service plan costs must be included in the saved Central US Azure Pricing Calculator estimate before provisioning. See the cost plan for estimates and their assumptions. Local Docker instructions above remain for Development only and do not describe the Azure network path.

### Database identity bootstrap

Azure resource deployment creates the server and database infrastructure; PostgreSQL application roles are initialized through a separately reviewed secure database operation. Create a least-privileged runtime identity for Player/API/Admin access and a distinct migration identity with only the DDL privileges required for the reviewed migrations. Do not grant database-owner or database-creation privileges to runtime identities. Deliver the runtime connection secret to the applications through Key Vault and provide migration credentials only to the temporary operations environment. Do not print either connection string in logs or deployment output.

No production database create, firewall, migration, or import command is provided here: Stage 2A authorizes Bicep authoring/local validation only, not resource provisioning or data operations.
