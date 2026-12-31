# PowerShot API Test Checklist (2026-12-31)

Honest scope: synthetic/demo data, test/bridge endpoints. Do not claim live
industrial SCADA, live regulatory filing, or real operator deployment.

## SCADA/PI simulator (`bridge/scada_simulator.py`)
Prereqs: `SCADA_Config__c.Enabled__c=true`, shared secret set in org +
`SCADA_SHARED_SECRET` env, OAuth token in `SCADA_ACCESS_TOKEN` env,
demo Well `PI_Tag__c` prefix matches `SCADA_SIM_WELLS`. Secrets env-only.

- [ ] `--self-test` passes (HMAC formula).
- [ ] `--dry-run --scenario normal` payload: OIL_FLOW/GAS_FLOW/PT/TT tags,
      ISO timestamps, pressure/temperature present. Nothing sent.
- [ ] Normal send: HTTP 200, `status=accepted`, `unmatchedTags=[]`,
      `measurementsQueued` = wells × 4 × ticks.
- [ ] Verify `Measurement__c` rows: tag-resolved Well, `External_Key__c`
      = `PI Historian|<tag>|<timestamp>`, flow→Gross_Volume, PT→Pressure,
      TT→Temperature.
- [ ] Replay scenario (identical body twice): second send creates no
      duplicate `Measurement__c` (idempotent upsert by External_Key__c).
- [ ] Bad-signature scenario: HTTP 401, no rows created (fail-closed).
- [ ] Unmatched scenario: HTTP 200, tag listed in `unmatchedTags`, no rows.
- [ ] Anomaly scenario: pressure spike + oil collapse visible in
      measurements / well telemetry card; quality=Uncertain noted
      (receiver does not persist quality today — known limit).
- [ ] Disabled config (`Enabled__c=false`): HTTP 401. Re-enable after.
- [ ] Rollup: run `WellProductionTelemetryRollupBatch`, monthly
      `Production_Allocation__c` sums Oil/Gas flow only; rerun = no duplicate.
- [ ] Storage guard: keep ticks/wells small in dev org (5 MB data limit);
      delete demo measurements after demo if needed.

## Other APIs (verify, don't assume)
- [ ] OilPriceAPI / EIA: Named Credential present, scheduled job last run
      success, prices stamped with sync date; key rotated if ever exposed.
- [ ] Slack HSE webhook: rotated 2026-12-31, test alert received in
      #hse-emergency, old webhook revoked. Secret never in chat/docs.
- [ ] WhatsApp: webhook signature verification + idempotent storage test;
      no live customer claim.
- [ ] Petrel / EPA CDX: classes exist, no Named Credential in org —
      pattern only until credentials + test endpoint proven.
- [ ] GTM/GA4: separate Store ecosystem, exclude from PowerShot counts.

## Agentforce actions (after New Version unblocks)
- [ ] Production history read-only question calls Get Production History.
- [ ] Well status transition asks confirmation before write; do not confirm
      in test. Same gate for PTW update + inventory movement.
- [ ] HSE severity, compliance overview, pipeline integrity, royalty
      estimate each called and grounded; unknown well = no-data, no invention.
