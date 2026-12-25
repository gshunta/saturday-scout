# Saturday Scout Azure Beta Cost Estimate

**Estimate source/date:** Operator-reviewed Azure Pricing Calculator export, created 2026-12-17 02:10 UTC (`ExportedEstimate.xlsx`)
**Region requested:** Central US (`centralus`)
**Status:** Operator reports the estimate was completed and reviewed. It is a planning estimate, not a spend cap; subscription-specific usage and prices may differ.

**Current operations SKU:** The approved temporary VM is `Standard_B2als_v2` (2 vCPUs, 4 GiB RAM), 10 hours/month. The operator reports Azure CLI found no subscription restrictions for this SKU in Central US. Recheck quota and capacity in pre-provisioning validation; the earlier `Standard_B1s` choice is obsolete.

## Executive summary

The approved design is one Central US Linux B1 App Service Plan shared by three sites, PostgreSQL Flexible Server 17 B1ms with 32 GiB, private delegated-subnet networking, Data Protection Blob/Key Vault resources, monitoring, and temporary operations infrastructure. The reviewed calculator estimates **$31.9657/month recurring** and **$35.0407/month total** when including 10 hours of the temporary VM, an E4 32-GiB Standard SSD LRS disk, and a Standard static IPv4 address. Rounded figures are **$31.97 recurring** and **$35.04 total**, leaving about **$14.96/month** beneath the approved $50 budget. The estimate includes $0 monitoring at the modeled ingestion level and $0 estimated bandwidth charges; actual ingestion, egress, backup usage, quota/price differences, and operation duration can raise costs. The disk line is modeled at $2.60/month despite only 10 hours of VM runtime; preserve the calculator's estimate but confirm actual disk billing and promptly delete it with the VM.

Only delegated-subnet private PostgreSQL is costed as the approved architecture. No public database endpoint and no Private Endpoint are included. The export includes a 5 GB Central US-to-East Asia transfer assumption in the temporary VM description, plus a 10 GB Internet egress item. East Asia transfer is **not an approved architectural requirement** and no technical dependency has been identified. Remove that assumption from the next calculator revision; do not infer it from this estimate. Preserve the full-month $2.60 disk cost in planning even though the VM is estimated at 10 hours, for conservative budgeting. The $50 monthly budget is not a platform spending cap.

## Pricing basis and limitations

1. The supplied export is `docs/phase2-planning/ExportedEstimate.xlsx` (sheet `estimate_gbt_beta`; the expected filename `azure-pricing-estimate-beta.xlsx` was not found). It was created at 2026-12-17 02:10 UTC and reports USD. We used its displayed per-resource monthly costs and total.
2. The calculator shows PostgreSQL Flexible Server B1ms, 730 hours, 32 GiB Premium SSD storage, zero additional backup storage, LRS, no extended support: **$18.1833/month** combined.
3. The calculator lists one Linux App Service B1 plan at **$13.14/month**, with the three sites sharing the plan.
4. The calculator includes Key Vault **$0.03**, private DNS **$0.54**, Storage **$0.0724**, and Azure Monitor **$0** at modeled usage.
5. Temporary operations line items are B2als v2 VM, 10 hours: **$0.425**; E4 Standard SSD LRS disk: **$2.60**; Standard static IP, 10 hours: **$0.05**. Combined temporary line items: **$3.075**. The calculator's VM description includes 5 GB outbound transfer to East Asia. This is not an approved requirement; remove it from the next calculator revision unless a technical dependency is identified. Retain the full-month disk charge for conservative budgeting.
6. Recurring subtotal: $18.1833 + $13.14 + $0.03 + $0.54 + $0.0724 + $0 = **$31.9657**. Total with temporary resources: $31.9657 + $0.425 + $2.60 + $0.05 = **$35.0407**.
7. The export is a reviewed estimate, not a guaranteed invoice. It assumes the modeled region, offer, usage and transfer; backup overage, actual logs, data transfer, service availability, taxes, and pricing changes can add charges. It excludes support plans, custom domains/certificates, email/SMS, CFBD fees, premium security add-ons, NAT Gateway, VPN/ExpressRoute, paid GitHub runners, and operator labor.

## Baseline monthly cost model

Assumptions: 730 hours/month, one Linux B1 plan shared by three App Services, one Flexible Server B1ms in Burstable tier, 32 GiB storage, delegated-subnet VNet private access, single-zone/non-HA, local-redundant backup with 7-day retention, one Standard GPv2 LRS storage account with two small Data Protection blobs, one Standard Key Vault, low beta request volume from the 15-concurrent-player target, one App Insights/Log Analytics workspace, no NAT Gateway, and one short-duration VM run during migration/import. The temporary VM cost is variable and must be entered from the selected VM SKU and expected hours in the saved calculator estimate.

| Meter | Monthly planning estimate | Basis / confidence |
|---|---:|---|
| App Service Linux B1 plan | $13.14 | Calculator: one B1 plan shared by three sites. |
| PostgreSQL 17 B1ms + 32 GiB storage | $18.1833 | Calculator combined server/storage line; zero additional LRS backup storage modeled. |
| Private DNS zone | $0.54 | Calculator: one private hosted zone. |
| Key Vault | $0.03 | Calculator modeled low operation count. |
| Storage account | $0.0724 | Calculator LRS/Hot GPv2 usage assumptions. |
| Azure Monitor | $0 | Calculator modeled 0.033 GB/day analytics ingestion. Actual usage may incur charges. |
| **Recurring baseline** | **$31.9657 (~$31.97)** | Sum of the recurring items above. |
| Temporary Linux `Standard_B2als_v2` VM | $0.425 | Calculator: 2 vCPU/4 GiB, 10 hours/month. |
| Temporary VM E4 Standard SSD LRS (32 GiB) | $2.60 | Calculator monthly disk line; delete with VM after each operation and confirm actual billing granularity. |
| Temporary Standard static public IPv4 | $0.05 | Calculator: 10 hours/month. No inbound internet access is allowed. |
| **Total estimate including temporary operations** | **$35.0407 (~$35.04)** | Calculator total. About $14.96 below the approved $50 monthly budget, before unmodeled/variable charges. |

The estimate leaves $14.96 monthly headroom against the budget, but the margin can be consumed by higher telemetry ingestion, backup storage above the included allowance, transfer, longer VM runtime, or unmodeled services. Treat Azure Cost Management alerts at $35/$45/$50 as notifications, not spending caps. Compare actual charges with the workbook after the first month and after operations tasks.

## Approved delegated-private monthly model

The approved design has no public PostgreSQL endpoint and no Private Endpoint charge. The VNet contains separate App Service integration and PostgreSQL delegated subnets, plus the private DNS zone. B1 regional VNet integration is included as a plan capability; there is no VNet gateway/NAT in the base design. The temporary `Standard_B2als_v2` VM runs about 10 hours/month for approved database operations, with E4 32-GiB LRS disk and Standard static public IP, and is deleted after each task. The $35, $45, and $50 alerts are notification thresholds, not spend caps.

## Cost controls

- Create monthly Cost Management alerts at **$35**, **$45**, and **$50** (configure actual/forecast notification thresholds as supported). Alerts notify; they do not stop spend or enforce a cap.
- Export daily cost data and review tags by resource.
- Keep one B1 instance; no deployment slots, NAT Gateway, VPN Gateway, private resolver, HA, geo-redundant backup, or always-running job runner without approval. Limit the temporary operations VM to about 10 hours per month and delete VM, disk, NIC, NSG, public IP, and temporary role assignments after each approved operation.
- Limit diagnostic categories and retention. Measure monthly App Insights and Log Analytics GB; do not enable verbose EF/HTTP payload logging.
- Keep backup retention at the approved minimum and test restoration. Monitor backup bytes/charges.
- Use LRS storage and Standard Key Vault unless the security review approves a higher redundancy/tier.
- Set PostgreSQL storage only as large as the supported minimum and actual dataset require; confirm PostgreSQL service minimums and IOPS/performance needs.
- Bicep budget alerts should target subscription/resource-group spend where available but cannot reliably enforce an invoice ceiling.
- Recalculate when changing Central US SKUs, network mode, custom domains/certificates, log retention, or App Service scaling.

## Pricing sources

- [Azure App Service on Linux pricing](https://azure.microsoft.com/en-us/pricing/details/app-service/linux/) — B1 specification and list-rate entry; page warns that estimates vary by agreement/date/region.
- [Azure Database for PostgreSQL Flexible Server pricing](https://azure.microsoft.com/en-us/pricing/details/postgresql/flexible-server/) — B1ms and storage price meters.
- [Azure Key Vault pricing](https://azure.microsoft.com/en-us/pricing/details/key-vault/) — transactions, software/HSM keys, and tier meters.
- [Azure Blob Storage pricing](https://azure.microsoft.com/en-us/pricing/details/storage/blobs/) — redundancy, capacity, operations, and transfer meters.
- [Azure Monitor pricing](https://azure.microsoft.com/en-us/pricing/details/monitor/) — ingestion and retention are usage-metered; pricing page notes first 5 GB/month allowance for eligible Analytics Logs billing accounts.
- [Azure DNS pricing](https://azure.microsoft.com/en-us/pricing/details/dns/) — private hosted zone and query meters.

## Estimate follow-up

The calculator estimate is reported reviewed and totals approximately $35.04/month. For the next calculator revision, remove the unapproved 5 GB Central US-to-East Asia transfer assumption unless a technical dependency is identified. Retain the full monthly E4 disk charge even though VM runtime is estimated at 10 hours. The 2026-12-24 read-only preflight confirmed PostgreSQL 17 `Standard_B1ms` (1 vCore) in Central US with `cores` usage/quota 0/384 and Burstable-family usage/quota 0/40; live service capacity remains a deployment-time check. `Standard_B2als_v2` has no catalog restriction, but the Standard Basv2 family quota is 0 and blocks the approved temporary VM. If actual pricing exceeds the $50 approved budget, request a new budget decision; do not weaken VerifyFull, private-key isolation, Data Protection durability, or no-public-DB-access requirements.
