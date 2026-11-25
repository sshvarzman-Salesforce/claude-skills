# Phase 1 - Prerequisites

Goal: everything the callback and voicemail flows depend on exists and is wired together. Audit first (read-only), show the user a PASS/FAIL table,
then fix the gaps one at a time, asking for names/choices where marked **ASK**.

Run the read-only audit first: `python3 scripts/audit_org.py --org <alias> --user <builder> --settings` and use its PASS/FAIL/WARN lines as the table below. (Pre-flight questions: `references/preflight.md`.)

| # | Item | Why it is needed | How to verify | Fix |
|---|---|---|---|---|
| 1.1 | Native Voice working | Callbacks/voicemail only exist on Salesforce Voice (Native Telephony) | A test inbound call creates `VoiceCall` with `VendorType='NativeVoice'` and (if recording is on) a `VoiceCallRecording`. Do NOT rely on `PermissionSetLicense NativeVoicePsl` (showed 0 seats while calls worked). `VoiceVendorLine`/`ContactCenterChannel` can be empty too. | Provisioning is manual / via Salesforce; stop and tell the user |
| 1.2 | Permission sets | Admin builds voice flows; reps handle calls and contact requests | `SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE Assignee.Username='<user>'` - expect `ContactCenterAdminNativeCCaaS` (builder), `ContactCenterAgentNativeCCaaS` (reps), optional Supervisor. `AgentforceContactCenterVoiceFlowPermSet` is tied to the *Cloud Integration User* license - it is for an integration user, do not try to assign it to people | Assign missing sets (ask first; permission changes) |
| 1.3 | Omni-Channel enabled | Contact requests and voice calls are routed by Omni-Channel | Retrieve Settings; `OmniChannel.settings` -> `enableOmniChannel=true` | Setup > Omni-Channel Settings |
| 1.4 | Number + Voice channel | The inbound number must run your Omni-Channel flow | Setup > Communication Channels shows the number and its Omni-Channel Routing section | MANUAL (UI). Flow link is done in Phase 2.3 |
| 1.5 | Service channel for Contact Requests | Work items need a channel; reps get a "Callback" tab/capacity in the utility | `SELECT DeveloperName, RelatedEntity FROM ServiceChannel` -> one with `RelatedEntity='ContactRequest'` | **ASK** channel name (Example: label/dev name `Callback`). Deploy `assets/serviceChannel.serviceChannel-meta.xml.template` (fill `{{CALLBACK_CHANNEL_LABEL}}`; file name = developer name; shape of `sfdc_phone`, `relatedEntityType=ContactRequest`; do NOT add `serviceChannelFieldPriorities`) |
| 1.6 | Routing configuration | Defines how work is spread across reps | `SELECT DeveloperName, RoutingModel, CapacityPercentage FROM QueueRoutingConfig` - need Most Available or Least Active (External is not compatible) and **Percentage of Capacity = 100** (callbacks are outbound voice calls that consume the rep's voice capacity) | Existing default AFCC config already qualifies (Example: `Default_Routing_Configuration_Agentforce_Contact_Center`). **ASK** reuse or create a new one (name). |
| 1.7 | Callback queue | Where callback requests wait for a rep | `Group` (Type=Queue) + `QueueSobject` rows for `ContactRequest` + `GroupMember` | **ASK** queue name; reuse an existing voice queue by adding ContactRequest to it, or create new. Metadata: `assets/queue.queue-meta.xml.template` (fill the `{{...}}` values or drop `queueMembers`; members go in `<queueMembers><users><user>` before `queueRoutingConfig`). A queue mapped to a contact center for voice-only cannot take member edits through metadata - do not add `VoiceCall` to it |
| 1.8 | Presence statuses | A rep only receives work for channels in their status | Retrieve `ServicePresenceStatus`; check `<channels>` | SDO tip: add the Callback channel to the existing presence statuses. Example: `All_Available` has `Callback` + `sfdc_phone`; `AvailableforVoice` ("Phone - Available") has only `sfdc_phone`, so reps on it do NOT get callbacks. **ASK** which statuses to update |
| 1.9 | SE tips | Avoid known demo failures | See below | See below |
| 1.10 | Recording, transcription, AI (voicemail only) | Capture Voice Message fails without recording; transcript needs transcription; summary needs Einstein Generative AI / Prompt Builder | Retrieve Settings: `ThunderbirdVoice.settings` (`enableCallRecording`, `enableCallTranscription`), `EinsteinGpt.settings` (`enableEinsteinGptPlatform`) | Setup > Voice settings (UI) or deploy the settings; `enableDefaultRecording` is NOT required |

## 1.9 SE tips (from the SDO Call Back Setup Guide)
- **Voice Call "On Create" flow:** in the standard SDO, `SDO Service - Voice Call - On Create` (associate contact, create case...) can leave the *automatic outbound callback stuck in "dialing"*.
  Disable it, or add a condition so it does not trigger on outbound calls. Check: `SELECT ApiName, IsActive FROM FlowDefinitionView WHERE ApiName='SDO_Service_Voice_Call_On_Create'` (Example org: already inactive).
- **Is Preview Callback must be set** (true or false) on the Contact Request; Help calls it optional, testing showed it is required.
- **Callback number must be a US number** (other countries not supported by AFCC as of March 2026).
- Callback attempts max 5; delay between attempts max 10,080 minutes (7 days). Without attempts set the customer gets one try.
- `Is Callback` must be true for the outbound call to be dialed automatically after the rep accepts.

## Phase 1 exit
Show the user the table with final statuses. Offer: "Phase 1 is complete. Continue to build the callback flow (Phase 2)?"
