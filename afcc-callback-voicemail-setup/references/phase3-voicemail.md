# Phase 3 - Add voicemail to the callback

Goal: the caller who asks for a callback can leave a short message; it is recorded, transcribed and summarized by AI, and the summary + transcript
appear on the callback Contact Request so the rep calls back prepared. Prerequisite: Phase 2 tested (offer the test first) and Phase 1.10 done
(call recording + transcription + Einstein Generative AI / Prompt Builder).

Capture Voice Message is a core Omni-Channel flow action: records on the inbound call (PSTN Salesforce resell/BYOC or WhatsApp); recording ends when
the caller hangs up or reaches the maximum duration (press-a-key to finish is planned for R266). Voice only. Transcripts are automatic and can be wrong.
No built-in email delivery or per-rep voicemail box.

## 3.0 Decide with the user
| Decision | Example | Notes |
|---|---|---|
| Where does the message fit? | Inside the callback branch (after pressing 1) | Alternative: a separate "leave a message" option, or a standalone voicemail-only flow (reference only: `assets/examples/Capture_Voice_Mail_Message.flow-meta.xml`, contains afcc IDs and a hard-coded callback number) |
| Max recording | 30 s (Help doc); 30-60 s is enough | Longer messages are harder to summarize |
| Beep | On | |
| Summary template | New template that returns a picklist category plus a summary | Or the standard `native_voice__VoiceMessageSummaryPrompt` ("Create voice message summary") |
| Delivery | Contact Request (callback); email = optional later | Email = record-triggered flow on VoiceCall + scheduled path (~1 min, recording file appears after the call ends) + Send Email with org-wide address |

## 3.1 Flow changes (callback branch, in order)
`Caller Choice (1)` -> **Play Prompt "Leave Message"** ("say your name and the reason after the beep, hang up when finished") ->
**Capture Voice Message** (`recordId`, max duration, play beep) -> Assignment `CallbackNumber` -> **Create Contact Request** -> **Route Work** (callback queue) ->
**Get Records VoiceCall** (`CallStatus`) -> **Decision `CallStatus` Not Equal `COMPLETED`**:
  - still connected (recording ended at the limit): **Play Prompt confirmation -> End Call**
  - hung up: finish (no prompt, no End Call).
Set the Capture element's timeout path target to a real end element.
Generate it with `scripts/render_callback_flow.py --voicemail on` (see Phase 2).

**Why the status check:** after the caller hangs up the call is COMPLETED; a Play Prompt then fails with "PlayPrompt action cannot run for the current call status",
fault paths do not catch it, and Salesforce rolls back the whole pending transaction (the Contact Request and the routing disappear). Leave fault paths OFF
End Call and the status lookup so real errors reach the admin by email. `CallEndDateTime` cannot be used for this check (it holds the call START time while active). Wrap picklist `CallStatus` in `TEXT()` inside formulas.

## 3.2 Voice message summary prompt template (Prompt Builder)
Type `native_voice__voiceMessageSummary` ("Voice message summary"), resource **Transcript** (`Input:Transcript`, `primitive://String`). Example `assets/AFCC_Voicemail_Reason_Summary.genAiPromptTemplate-meta.xml`
returns `Category | Summary` where Category is one of the Request Reason picklist values (Account, Billing, Case, General, Order, Product, Other).
- Deploy then **activate**: set `<activeVersionIdentifier>` to the version's `<versionIdentifier>` (retrieve once to read it). Otherwise flows fail with "[PR0000] No active template version".
- A template referenced by an active flow (or any old flow version) cannot be redeployed with changes: create a new template with a new developer name and repoint the flow.
- Test directly: `sf api request rest /services/data/v68.0/actions/custom/generatePromptResponse/<TemplateName> -X POST -b '{"inputs":[{"Input:Transcript":"..."}]}'`.
- Fetch a real transcript: `.../actions/standard/getConvTscpForRecord` with `{"inputs":[{"recordId":"<VoiceCall Id>"}]}`.
- Optional per the Help doc: you may skip the custom template and use the default *Create voice message summary* action.

## 3.3 Record-triggered summary flow (`assets/AFCC_Voicemail_Summarize_Callback.flow-meta.xml`)
Object ContactRequest, Create, After save (Actions and Related Records). Entry filter **`WhatId Contains 0LQ`** (0LQ = VoiceCall prefix; a *formula* on the polymorphic WhatId is rejected).
Paths: (1) "Run Asynchronously" (`pathType` AsyncAfterCommit) = fast attempt; (2) scheduled path 1 minute = backup.
Steps: Get Conversation Transcript for Record (`$Record.WhatId`) -> Decision "Needs Summary?" (transcript not blank AND description does not already contain "Transcript:", null-safe formula `IF(ISBLANK(...), false, CONTAINS(...))`) ->
Create voice message summary / `generatePromptResponse` with the template (store output in a variable through `outputParameters`; `create_summary.promptResponse` auto-reference is invalid) ->
Update the Contact Request: **Request Reason** = category (CASE mapping to the picklist, default `Other`), **Request Description** = summary + blank line + "Transcript:" + transcript.
Observed latency: ~1 minute (fast path usually runs before the transcript exists; backup path completes it).

## 3.4 Page layout
Make sure Request Description and Request Reason are on the Contact Request layout; the Call Audio Player and transcript are on the related Voice Call.

## 3.5 Offer the test
See Phase 4. Typical results: request created the instant the recording ends; summary visible ~1 min later; recording playable on the voice call.

## 3.6 Voicemail by email - NOT part of this skill (background notes only)
Decision: this skill does not build the email option. After the Phase 3 test, tell the user it is a possible follow-up they can explore with their own Claude session, and point them to these notes. Status: described in the Feature Guide (Journey B); never built or tested in any org.

**What it is:** the recording and transcript are emailed to a rep, a team inbox or a supervisor (caller number, time, duration, transcript in the body, recording attached, optional download link). There is no built-in feature or template; it is a flow.

**Ask the user:** 1) do they want it; 2) design A or B (below); 3) recipients (rep / team inbox / supervisor / distribution list); 4) sender = a verified org-wide email address (create + verify one if none: `SELECT Address FROM OrgWideEmailAddress`); 5) subject / body wording; 6) include the AI summary?

**Prerequisites:** call recording + transcription ON (already required), verified org-wide email address, Setup > Deliverability = All email (sandboxes often default to system email only), recipients decided.

| | Design A (as in the guide) | Design B (recommended for this skill's build) |
|---|---|---|
| Trigger | Omni flow sets a flag on VoiceCall (guide demo: custom checkbox `Is Voicemail__c`); record-triggered flow on VoiceCall (updated, flag = true, only when updated to meet the condition, Optimize for Actions and Related Records) | Extend the existing summary flow (`AFCC_Voicemail_Summarize_Callback`, on ContactRequest create) with a Send Email step |
| New objects | Custom checkbox + FLS + new flow | None |
| Covers | Any voicemail, with or without a callback request | Only voicemails that created a callback request |
| Includes AI summary | Only if you add the summary step | Yes (already computed) |

**Steps (both designs):**
1. Scheduled path ~1 minute after the trigger (the recording file exists only after the call ends; skip the delay in design B if running inside the existing 1-minute backup path).
2. Get Records `VoiceCallRecording` where `VoiceCallId` = the voice call (gives `DurationInSeconds` and `MediaContentId`, a ContentDocument Id).
3. Get Records `ContentVersion` where `ContentDocumentId` = `MediaContentId` and `IsLatest = true`.
4. Get Conversation Transcript for Record (`recordId` = voice call); replace the `<br>` tags with line breaks: `SUBSTITUTE(text, "<br>", BR())`.
5. (Design A, optional) update the VoiceCall with duration/transcript custom fields.
6. Send Email: sender = org-wide address, recipients, subject "New voicemail - {record name}", body with caller number (`FromPhoneNumber`), time, duration, transcript and a note that the transcript is automatic and may contain errors; Attachment ID = ContentVersion Id.
7. Test: leave a voicemail, hang up, check the inbox ~1-2 minutes later; verify attachment plays and the transcript is readable. Record the result in `references/lessons.md`.

**Cautions:** recordings are customer data - send only to the people who will act on them; attachment size limits apply (add a link as well); transcripts can be wrong; keep fault paths off the lookups so errors reach the admin.

**Requirements checklist for the email option (beyond the org-wide address)** - checked read-only in the Sumr26 org unless noted:
| Needed | Why | Status in Sumr26 |
|---|---|---|
| Org-wide email address that is **verified** and available to the flow's running user (Automated Process) | Sender for `senderType=OrgWideEmailAddress` + `senderAddress` | `<org-wide-sender-address>`, `IsAllowAllProfiles=true`; verification state not visible by query - confirm in Setup > Organization-Wide Addresses |
| **Email deliverability** = All email | Sandboxes/some orgs default to system email only (flow emails silently not sent) | not checked (Setup > Deliverability); can be read from the EmailAdministration settings |
| Decided recipients (rep, shared inbox, supervisor, DL) | Static address(es) in the flow are simplest; the Contact Request owner is the queue until a rep accepts, so "email the rep" needs extra logic | **ask** |
| Recording reachable by the flow | `VoiceCallRecording.MediaContentId` (ContentDocument Id) -> `ContentVersion` (`IsLatest`) -> Id used as `attachmentId` | 30 s recording = ~240 KB mp3 (title `<VoiceCallId>_<guid>`), far below mail limits |
| Send Email action (`emailSimple`) inputs | `senderType`, `senderAddress`, `emailAddresses`, `emailSubject`, `emailBody` (+ `sendRichBody`), `attachmentId`/`attachmentIdCollection`, optional `relatedRecordId` + `logEmailOnSend` | action present, all inputs confirmed |
| Transcript text cleanup | Transcript contains `<br>`; use `SUBSTITUTE(text, "<br>", BR())` | already used in the summary flow |
| Timing | Recording file exists only after the call ends (uploaded at the end of the recording); trigger after the call or on a ~1 minute scheduled path | observed upload within ~0-2 s of recording end |
| Daily limits | Single emails to external recipients are limited per day; one email per voicemail is normal volume | n/a |
| Privacy decision | Recording + transcript are customer data; attachment vs. public download link (a link needs a ContentDistribution record = public URL) | **ask**; default = attachment only |
| Optional | Link to the voice call record (needs the org's My Domain URL), log the email on a record (`logEmailOnSend` + `relatedRecordId`), include the AI summary | **ask** |
Design A additionally needs the flag field on VoiceCall (custom checkbox) and its own record-triggered flow; design B needs neither.
