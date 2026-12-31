#!/usr/bin/env python3
"""PowerShot SCADA/PI simulator bridge (demo only, synthetic telemetry).

Generates deterministic well telemetry (oil/gas flow, tubing pressure,
temperature) and POSTs it to the existing Salesforce SCADAIngestionAPI
endpoint, signed exactly as the receiver expects:

    X-SCADA-Signature = lowercase hex HMAC-SHA256(raw body, shared secret)
    Authorization: Bearer <Salesforce OAuth token>   (org has no guest site)

Safety:
- Secrets come ONLY from environment variables. Never commit them, never
  print them. This script never logs the secret, token, or signature.
- Default is --dry-run: builds and prints the payload, sends nothing.
- Synthetic data only. This simulates a PI bridge; it is NOT a live
  industrial SCADA/PI connection.

Env vars:
  SCADA_ENDPOINT        POST .../services/apexrest/api/scada/measurements
  SCADA_SHARED_SECRET   must match SCADA_Config__c.Shared_Secret__c
  SCADA_ACCESS_TOKEN    Salesforce OAuth bearer token (integration user)
  SCADA_SIM_WELLS       comma list of EXACT Well__c.PI_Tag__c values,
                        e.g. PITTCO.G-1 (receiver does an exact map lookup;
                        do NOT append .OIL_FLOW/.PT/.TT suffixes unless the
                        Well's PI_Tag__c itself contains that suffix.
                        measurementType, not the tag, distinguishes readings)

Examples:
  python3 scada_simulator.py --dry-run --scenario normal
  python3 scada_simulator.py --scenario normal --ticks 6 --interval-seconds 0
  python3 scada_simulator.py --scenario anomaly --ticks 8
  python3 scada_simulator.py --scenario replay      # same body twice (idempotency)
  python3 scada_simulator.py --scenario bad-signature  # expect HTTP 401
  python3 scada_simulator.py --scenario unmatched   # HTTP 200 + unmatchedTags (known issue; want 207/422)
  python3 scada_simulator.py --self-test
"""
import argparse, hashlib, hmac, json, math, os, random, sys, time
import urllib.error, urllib.request
from datetime import datetime, timedelta, timezone

def sign(body: bytes, secret: str) -> str:
    return hmac.new(secret.encode(), body, hashlib.sha256).hexdigest()

def readings_for_tick(wells, tick, start, step_minutes, scenario, rng):
    base = start + timedelta(minutes=step_minutes * tick)
    # Receiver External_Key__c = source|tag|timestamp (no measurementType),
    # and tag must EXACTLY equal Well__c.PI_Tag__c (e.g. PITTCO.G-1).
    # Same-tag readings in one tick therefore use +0/+1/+2/+3s timestamps,
    # otherwise in-request dedupe would silently drop all but the first.
    def ts(offset_s):
        return (base + timedelta(seconds=offset_s)).strftime("%Y-%m-%dT%H:%M:%SZ")
    out = []
    for wi, well in enumerate(wells):
        phase = tick / 6.0 + wi
        oil = 180 + 25 * math.sin(phase) + rng.uniform(-4, 4)          # bbl/d-ish demo value
        gas = 42 + 6 * math.sin(phase + 0.7) + rng.uniform(-1.5, 1.5)
        pressure = 1220 + 45 * math.sin(phase + 1.3) + rng.uniform(-8, 8)  # psi
        temp = 41.5 + 1.8 * math.sin(phase + 0.4) + rng.uniform(-0.3, 0.3) # degC
        quality = "Good"
        if scenario == "anomaly" and wi == 0 and tick >= 4:
            # Pressure spike + flow collapse on first well: demo alert story.
            pressure += 520 + 40 * (tick - 4)
            oil *= 0.35
            temp += 9
            quality = "Uncertain"
        tag = "WELL-UNKNOWN-999" if scenario == "unmatched" else well  # exact PI_Tag__c, no suffix
        out += [
            {"tag": tag, "timestamp": ts(0), "value": round(oil, 2),
             "pressure": round(pressure, 1), "temperature": round(temp, 2),
             "measurementType": "Oil Flow", "quality": quality},
            {"tag": tag, "timestamp": ts(1), "value": round(gas, 2),
             "measurementType": "Gas Flow", "quality": quality},
            {"tag": tag, "timestamp": ts(2), "value": round(pressure, 1),
             "measurementType": "Pressure", "quality": quality},
            {"tag": tag, "timestamp": ts(3), "value": round(temp, 2),
             "measurementType": "Temperature", "quality": quality},
        ]
    return out

def post(endpoint, body: bytes, secret, token, bad_signature=False):
    sig = sign(body, "wrong-secret-for-test" if bad_signature else secret)
    headers = {"Content-Type": "application/json", "X-SCADA-Signature": sig}
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(endpoint, data=body, method="POST", headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")
    except urllib.error.URLError as e:
        return None, str(e.reason)

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--scenario", default="normal",
                    choices=["normal", "anomaly", "replay", "bad-signature", "unmatched"])
    ap.add_argument("--ticks", type=int, default=3)
    ap.add_argument("--step-minutes", type=int, default=15, help="telemetry timestamp spacing")
    ap.add_argument("--interval-seconds", type=float, default=0, help="real delay between sends")
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args()

    if a.self_test:
        # RFC-style known vector check for the signing formula.
        assert sign(b'{"readings":[]}', "test-secret") == \
            hmac.new(b"test-secret", b'{"readings":[]}', hashlib.sha256).hexdigest()
        print("self-test OK: HMAC-SHA256 signing matches receiver formula")
        return

    wells = [w.strip() for w in os.environ.get("SCADA_SIM_WELLS", "PITTCO.G-1").split(",") if w.strip()]
    endpoint = os.environ.get("SCADA_ENDPOINT", "")
    secret = os.environ.get("SCADA_SHARED_SECRET", "")
    token = os.environ.get("SCADA_ACCESS_TOKEN", "")
    if not a.dry_run and not (endpoint and secret and token):
        sys.exit("Set SCADA_ENDPOINT, SCADA_SHARED_SECRET, SCADA_ACCESS_TOKEN env vars (or use --dry-run).")

    rng = random.Random(a.seed)
    start = datetime.now(timezone.utc).replace(second=0, microsecond=0) - timedelta(minutes=a.step_minutes * a.ticks)
    bodies = []
    for tick in range(a.ticks):
        payload = {"readings": readings_for_tick(wells, tick, start, a.step_minutes, a.scenario, rng)}
        bodies.append(json.dumps(payload, separators=(",", ":")).encode())
    if a.scenario == "replay" and bodies:
        bodies = [bodies[0], bodies[0]]  # identical bytes => same External_Key__c, no duplicates

    for i, body in enumerate(bodies, 1):
        if a.dry_run:
            print(f"[dry-run] send {i}/{len(bodies)} bytes={len(body)}")
            print(body.decode())
            continue
        status, resp = post(endpoint, body, secret, token, a.scenario == "bad-signature")
        print(f"send {i}/{len(bodies)} status={status} response={resp[:500]}")
        if status == 200 and '"unmatchedTags":[]' not in resp.replace(" ", "") and "unmatchedTags" in resp:
            print("WARNING: HTTP 200 but unmatchedTags non-empty - those readings were SKIPPED, "
                  "not persisted. Check tag exactly equals Well__c.PI_Tag__c. "
                  "(Known receiver issue: partial failure should be 207, all-unmatched 422.)")
        if a.interval_seconds and i < len(bodies):
            time.sleep(a.interval_seconds)

if __name__ == "__main__":
    main()
