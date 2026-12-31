# PowerShot API Test Checklist (2026-12-31)

Honest scope: synthetic/demo data, test/bridge endpoints. Do not claim live
industrial SCADA, live regulatory filing, or real operator deployment.

## Verified results (2026-12-31)
- [x] OilPriceAPI: **working, HTTP 200**, WTI price returned/synced.
- [ ] EIA: **HTTP 403** — Named Credential has **no API-key field**
      populated/configured for EIA. Fix: add key via External Credential /
      protected custom setting (never commit it), retest; rotate key if
      the older hardcoded-key note was ever real.
- [ ] WhatsApp: **placeholder only** — credential/config is a placeholder,
      not a live Meta token. No live WhatsApp claim until real token +
      webhook signature + idempotent-storage test pass.
- [x] SCADA: signed simulator reading **persisted** as `Measurement__c`
      when `tag` exactly matched Well `PI_Tag__c` (e.g. `PITTCO.G-1`).
      Suffixed tags (`PITTCO.G-1.OIL_FLOW`) do **not** match unless
      `PI_Tag__c` itself contains the suffix.
- [x] Slack HSE webhook: rotated 2026-12-31, test alert received in
      #hse-emergency, old webhook revoked. Secret never in chat/docs.

## SCADA/PI simulator (`bridge/scada_simulator.py`)
Prereqs: `SCADA_Config__c.Enabled__c=true`, shared secret set in org +
`SCADA_SHARED_SECRET` env, OAuth token in `SCADA_ACCESS_TOKEN` env,
`SCADA_SIM_WELLS` = comma list of **exact** `Well__c.PI_Tag__c` values
(e.g. `PITTCO.G-1`), no `.OIL_FLOW/.PT/.TT` suffixes. Secrets env-only.
`measurementType` distinguishes readings; simulator offsets same-tag
timestamps +0/+1/+2/+3s because `External_Key__c=source|tag|timestamp`
has no type and dedupe would drop same-timestamp readings.

- [ ] `--self-test` passes (HMAC formula).
- [ ] `--dry-run --scenario normal` payload: tag exactly `PI_Tag__c`,
      Oil/Gas/Pressure/Temperature types, offset ISO timestamps,
      pressure/temperature present. Nothing sent.
- [ ] Normal send: HTTP 200, `status=accepted`, `unmatchedTags=[]`,
      `measurementsQueued` = wells × 4 × ticks.
- [ ] Verify `Measurement__c` rows: tag-resolved Well, `External_Key__c`
      = `PI Historian|<exact tag>|<timestamp>`, flow→Gross_Volume,
      Pressure→Pressure, Temperature→Temperature.
- [ ] Replay scenario (identical body twice): second send creates no
      duplicate `Measurement__c` (idempotent upsert by External_Key__c).
- [ ] Bad-signature scenario: HTTP 401, no rows created (fail-closed).
- [ ] Unmatched scenario: **known issue — HTTP 200** with tag in
      `unmatchedTags`, no rows. Callers must inspect the body, not just
      status. Recommended receiver fix: **207** partial match,
      **422** none matched. Simulator prints a warning on 200+unmatched.
- [ ] Anomaly scenario: pressure spike + oil collapse visible in
      measurements / well telemetry card; quality=Uncertain noted
      (receiver does not persist quality today — known limit).
- [ ] Disabled config (`Enabled__c=false`): HTTP 401. Re-enable after.
- [ ] Rollup: run `WellProductionTelemetryRollupBatch`, monthly
      `Production_Allocation__c` sums Oil/Gas flow only; rerun = no duplicate.
- [ ] Storage guard: keep ticks/wells small in dev org (5 MB data limit);
      delete demo measurements after demo if needed.

## Other APIs (verify, don't assume)
- [x] OilPriceAPI: 200 WTI (above). EIA: 403, no key field (above).
- [ ] WhatsApp: placeholder (above); signature + idempotency test pending.
- [ ] Petrel / EPA CDX: classes exist, no Named Credential in org —
      pattern only until credentials + test endpoint proven.
- [ ] GTM/GA4: separate Store ecosystem, exclude from PowerShot counts.

## Agentforce actions (after New Version unblocks)
- [ ] Production history read-only question calls Get Production History.
- [ ] Well status transition asks confirmation before write; do not confirm
      in test. Same gate for PTW update + inventory movement.
- [ ] HSE severity, compliance overview, pipeline integrity, royalty
      estimate each called and grounded; unknown well = no-data, no invention.
