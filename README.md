# PowerShot — Salesforce Oil & Gas Operations Platform

PowerShot is a Salesforce platform covering the Oil & Gas value chain, from
mineral-rights and lease acquisition through wells, production, pipelines,
refining, terminals and retail fuel sales, with HSE, permit-to-work and
regulatory compliance across every segment.

- Interactive documentation: https://abdoaddouli.github.io/Powershot/01-company-overview.html
- JV Partner Portal (Experience Cloud): https://orgfarm-4d94271bcc-dev-ed.develop.my.site.com/PowerShot
- Portfolio: https://abdoaddouli.github.io/portfolio/

## Honest status (2027-01-01)

This is a developer-edition demonstration platform with synthetic/seeded data,
not a production deployment for a real operator.

Verified in the org on 2026-12-31: PowerShot app with wells, production
allocations, HSE incidents, joint ventures, invoices and portal access
requests (23 requests); 9 active triggers; 12 Flows in the org (9 active);
O&G Operations Assistant Version 2 live (4 subagents, 8 custom Apex actions,
confirmation-gated writes); PowerShot Portal Agent Version 2 live on the JV
Partner Portal (read-only guidance, Enhanced Chat v2, Omni-Channel routing);
Slack HSE webhook rotated and tested; data storage 38%; OilPriceAPI live;
EIA tested successfully; SCADA HMAC simulator persisted a Measurement
(synthetic); WhatsApp outbound received and inbound webhook test verified,
Meta app published (real inbound needs a separate production number).
Demos: https://abdoaddouli.github.io/portfolio/#powershot

Known limits, stated plainly:

- Internal agent write actions are confirmation-gated and were not executed
  in testing; portal agent is read-only guidance with no write actions.
- SCADA/PI, Petrel and EPA/CDX are integration patterns verified against
  test/bridge endpoints in a dev org. No SCADA, Petrel or EPA Named
  Credential was present in the org audit, so do not claim live industrial
  SCADA or live regulatory filing.
- The JV portal logged-in partner isolation test (a partner user seeing only
  their Account-matched data) still needs to be run and recorded.
- Org health items are open: security score, storage, invalid Apex classes
  and test-data cleanup. See `docs/P1_CLEANUP.md`.

## Counting basis

Older documents quote different totals because they count different things.
Use this basis from now on and date every count:

| Component | Source in this repo (2026-12-31) | Org audit (2026-12-31) |
| --- | --- | --- |
| Apex classes | 65 class files incl. tests, portal/access and Store/GTM | 103 custom classes incl. tests |
| Triggers | 9 | 9 active |
| Flows | 11 | 12 unmanaged, 9 active |
| LWC | 29 folders incl. portal/auth/Store | ~29 custom LWC |
| Objects | 39 folders incl. standard objects + platform event | exact custom count not verified |
| Permission sets | 23 incl. GTM/access/internal | 176 total incl. standard |
| GenAI plugins | 12 | 7 topics + router visible |
| Named Credentials | 9 in source | 7 in org |

The Store/GTM/GA4 ecosystem shares this repo/org and is a separate project;
exclude it from core PowerShot counts and say so when quoting numbers.

## Architecture

- Thin triggers delegating to Apex service classes; Queueable/Batch/
  Schedulable Apex for callouts, pricing sync, telemetry rollup and
  compliance jobs.
- Named/External Credentials for external APIs; HMAC fail-closed inbound
  REST for SCADA-style telemetry and WhatsApp.
- Platform Events + Queueable for Slack HSE alerts.
- Record-triggered and scheduled Flows alongside Apex schedulers.
- Experience Cloud JV Partner Portal: private OWDs, Account-based Sharing
  Set, `with sharing` portal controllers, CRUD/FLS checks.
- Agentforce O&G Operations Assistant with confirmation-gated writes.

## Business segments

- Upstream: leases, land parcels, wells, well operations, production
  allocations, joint ventures.
- Midstream: pipelines, stations, measurements, inspections,
  transportation nominations, SCADA/PI-style telemetry.
- Downstream: refineries, terminals, fuel inventory, retail outlets,
  supply agreements.
- Cross-domain: HSE incidents/observations, permits to work, regulatory
  permits, compliance reports, work orders, contracts, invoicing.

## Demo story

Well to revenue: lease -> well lifecycle -> telemetry/production allocation
-> JV billing/invoice -> partner portal royalty view -> agent explains
compliance/HSE, with confirmation before any write.

## Documentation in this repo

- `POWERSHOT_DOCUMENTATION.md` — main technical documentation (check its
  date; counts may lag the table above).
- `DATA_MODEL.md`, `BUSINESS_PROCESS_MAPPING.md`,
  `PowerShot_ARCHITECTURE.md`, `API_INTEGRATIONS.md`,
  `EXPERIENCE_CLOUD_PORTAL_ARCHITECTURE.md`, `SCADA_PI_INTEGRATION.md`,
  `HEADLESS_360_ARCHITECTURE.md`, `docs/headless_audit.md`.
- `docs/P1_CLEANUP.md` — prioritised cleanup checklist from the
  2026-12-31 audit.

## Develop

Salesforce DX project. Authorize an org with `sf org login web`, deploy with
`sf project deploy start`, run tests with `sf apex run test`. Metadata lives
in `force-app/main/default/`; see `sfdx-project.json` for package/API
settings. Never commit API keys, webhook URLs or tokens: use Named
Credentials / External Credentials and protected custom settings.
