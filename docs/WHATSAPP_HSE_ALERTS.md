# WhatsApp HSE Alerts

Verified in org 2027-01-01: High/Critical `HSE_Incident__c` on a linked Account alerts
opted-in Contacts (`WhatsApp_Opt_In__c=true`, `MobilePhone` set) in parallel with Slack.
`hello_world` template delivered to the verified recipient; detailed incident text
(severity/type/location/incident/date/status) delivered after the recipient replied,
opening the 24h customer-service window. Audit rows WA-00003..WA-00008, tests 2/2.

## Flow
Trigger `HSEWhatsAppAlertTrigger` (insert, becoming High/Critical, Account change)
→ `HSEWhatsAppAlertService` Queueable → audit/dedupe `WhatsApp_Message__c` row first
(unique `Dedupe_Key__c` = incident:contact:template, no phone stored)
→ `WhatsAppOutboundService.sendTemplate(..., powershot_hse_alert, fr, 6 params)`
→ if Meta rejects (template not yet approved), detailed `sendText` fallback.

## Before production
1. Set `WhatsApp_Config__c.WABA_ID__c`, run `WhatsAppOutboundService.createHSETemplate()`,
   wait for Meta approval — then details deliver outside the 24h window with no code change.
2. Collect explicit opt-in + timestamp per client/JV contact; international phone format.
3. Test-number recipients must be in Meta's allowed list (error 131030 otherwise);
   real inbound/production number still pending. Never register a personal number.
4. Grant FLS/layouts beyond admin; JV contacts limited to direct Account until
   AccountContactRelation is enabled. Cap 90 sends/job.
5. Secrets stay in External Credential / protected config — never commit tokens,
   App Secret, verify token, webhook URLs, or personal phone numbers.

Note: source reconstructed from the verified org implementation/behaviour for version
control; re-export from org (sf project retrieve) to confirm byte-for-byte parity.
