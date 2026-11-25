# Example values - `afcc` org (Salesforce Trial Org Request & Manage, org ID <org-id>)

Use as an illustration only; always ask for the user's own names/IDs.

| Item | Example |
|---|---|
| Alias / user | `afcc` / <builder-username> |
| Voice channel number flow (before) | `Inbound_Voice_Calls_Route_to_Agntforce_Voice_Agent` (routes to queue `General Voice`) |
| Phase 2/3 flow | `AFCC_Callback_Flow` (label "AFCC Callback Flow"), version 5 at time of writing |
| Voicemail-only reference flow | `Capture_Voice_Mail_Message` (standalone, record -> callback -> disconnect) |
| Summary flow | `AFCC_Voicemail_Summarize_Callback` (record-triggered on ContactRequest) |
| Prompt template | `AFCC_Voicemail_Reason_Summary` (older `CustomerDefinedTemplate` also exists) |
| Live-call queue / channel | `General Voice` (`SDO_Service_Voice_Call`) / `sfdc_phone` |
| Callback queue / channel | `Callbacks` (developer name `Voicemail_Callbacks`) / `Callback` (ContactRequest) |
| Routing configuration | `Default_Routing_Configuration_Agentforce_Contact_Center` (Most Available, 100%) |
| Presence statuses | `All - Available` (Callback + Phone + more); `Phone - Available` (Phone only) |
| Test caller | <test-caller-number> (matches a contact in the org) calling <voice-number> |
| Callback settings | Preview = true, attempts = 3, delay = 15 min |
| Max recording | 30 seconds, beep on |
| Voice profile / language | Juniper / en-US |
| Inactive SDO flow | `SDO_Service_Voice_Call_On_Create` (kept inactive) |
