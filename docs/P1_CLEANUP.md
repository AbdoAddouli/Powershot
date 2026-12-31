# PowerShot P1 Cleanup Checklist

From the 2026-12-31 org + repo + documentation audit. Ordered by risk.
Check items off only with evidence (test run, screenshot, or commit).

## P1 — Security (do first, needs account owner)

- [ ] Rotate/revoke the Slack webhook whose secret is visible in a Named
      Credential URL in Setup. Move the secret out of the URL into a
      proper credential store. Never paste the old or new value in chat,
      docs, or commits.
- [ ] Rotate the EIA API key if the hardcoded key mentioned in older audit
      notes was ever real, remove it from source, and purge it from Git
      history. Code search on 2026-12-31 returned incomplete results, so
      absence is not proven.
- [ ] Remove org identifiers (org ID, admin username) from
      `docs/headless_audit.md` before sharing it further.
- [ ] Justify or tighten `without sharing` batch classes and
      `MarketDataController`.

## P1 — Broken / unproven automation

- [x] Source-fix the three scheduled Flows that referenced `$Record`
      with no entry filters (`Inspection_Due`,
      `Production_Reconciliation`, `Retail_Inventory_Alert`): converted
      to Get Records + Loop (the `Land_Lease_Expiration` pattern) and set
      to Draft in source on 2026-12-31 so a deploy cannot activate them.
- [ ] Deploy those three Flows, debug each with a test record, add a
      duplicate guard (same record must not create a new inspection /
      report / task every run), then activate in the org. Not done yet:
      org Flows were not changed or activated.
- [ ] Grant `classAccess` on the matching `O_G_*` permission sets for each
      agent/service Apex class (audit found zero `classAccess` across the
      `O_G_*` sets), then test as a role user and as the agent user.
- [ ] Wire and live-test each Agentforce action before claiming it:
      classify HSE severity, compliance overview, pipeline integrity,
      update PTW status, record inventory movement, production history,
      royalty calculation, transition well status (confirmation-gated).
- [ ] Recompile/fix the invalid Apex classes flagged in Setup Home and
      rerun the full test suite; record date, pass count and coverage.
      Older claims (97/97 at 40% org-wide, 78/78) are dated snapshots,
      not current proof.

## P1 — Portal proof

- [ ] Create/verify a Partner Community test user, log in to the portal,
      and record that they see only their Account-matched wells,
      production, invoices, compliance and HSE records.
- [x] Fix the portal access form typo ("Companym" -> "Company") in
      `customRegister.html` source on 2026-12-31.
- [ ] Deploy `customRegister` and publish the PowerShot Experience site,
      then verify the live SelfRegister page. Not done yet.
- [ ] Decide the duplicate Experience Cloud sites (keep PowerShot, retire
      or rename the inactive duplicate) — deletion needs explicit approval.

## P2 — Data and demo hygiene

- [ ] Clean test records out of demo views (Slack test HSE Critical
      incidents, test joint venture) or move them to a clearly labelled
      test account.
- [ ] Add usable All list views for Production Allocations, Joint
      Ventures and Invoices.
- [ ] Populate or remove the empty Well Production Trend dashboard.
- [ ] Resolve the `Is_Declining__c` field-type conflict (Picklist in
      source vs Checkbox in org; seeders using Yes/No strings).

## P2 — Repo and documentation drift

- [x] Replace the generic Salesforce DX template README with a PowerShot
      README stating honest status and a dated counting basis
      (2026-12-31).
- [ ] Align counts/dates in `POWERSHOT_DOCUMENTATION.md`,
      `PROJECT_DESCRIPTION.md` and the documentation site with the README
      counting basis; pick four segments vs seven domains and use one.
- [ ] Separate Store/GTM/GA4 assets from core PowerShot counts, or move
      them to their own package directory.
- [ ] List temp/retrieve artifacts for deletion approval (do not delete
      without explicit go-ahead): `temp/`, `org_custom_objects.json`,
      `supply_agreement_describe.json`, root `PowerShot Demo` (1 byte),
      CSV failure logs and stray JSON describes if present.
- [ ] Fix API version statements (66.0 vs 67.0) to match
      `sfdx-project.json` and deployed metadata.

## Honesty boundaries for portfolio/CV/posts

- Synthetic/seeded demo data; no real operator deployment.
- SCADA/Petrel/EPA: integration patterns against test/bridge endpoints,
  not live industrial systems or live regulatory filing.
- Agentforce: topics built; actions claimed only after live tests pass.
- Portal: site live; partner isolation claimed only after the test above.
