# Lessons and gotchas (verified in the afcc org, Nov 2026)

## Flows - authoring
- Omni-Channel flows are `RoutingFlow` metadata. Never edit the active flow in place without a local backup; each deploy creates a new version (old ones stay in the org).
- Voice actions (`playPromptAsyncAction`, `captureVoiceMessageAsyncAction`, `endCallAsyncAction`) are only accepted when the XML matches what Flow Builder writes:
  `actionName`=`actionType`, `isWaitUntilCompleted=true`, `offset=1`, `offsetUnit=Days`, `timeoutPathUsage=DisableTimeoutPath`, `recordId` as `<stringValue>{!recordId}</stringValue>`.
  Hand-made elements with `versionString`/`offset 0` fail with "We can't find the ... action".
- `checkAvailabilityForRouting`: no `versionString`; `serviceChannelId` as `<stringValue>` of the channel Id; `selectedOutputs` = **`GET_ALL`** ("Return all"). `ALL` fails at runtime
  ("No enum constant ...CheckAvailabilitySelectOutputsEnum.ALL").
- Play Prompt with keypad input needs `userResponseSettings=true`, `responseValues` (e.g. `1,2`), and **min/max input length** (else "You must specify a value for the Maximum Input Value Length"). The keypad result is read as `<PromptElement>.dtmfInput`.
- Get Records output assignment: `<outputAssignments><assignToReference>Var</assignToReference><field>FromPhoneNumber</field></outputAssignments>`.
- Top-level Flow elements must be grouped alphabetically (all `recordLookups` contiguous, etc.) or deploy fails with "Element ... is duplicated at this location".
- Unknown references (action outputs) are only validated on an Active deploy / `--dry-run` of an Active flow. Probe candidates with dry-runs.
- A scheduled/async path on a record-triggered flow cannot use a formula on a polymorphic field like `WhatId`; use an entry filter (`WhatId Contains 0LQ`).
- Auto-stored action output references can be invalid (`create_summary.promptResponse`); map outputs to a variable with `<outputParameters>`.
- Null-safe formulas: `CONTAINS(null, "x")` returns null, not false - a Decision `= false` then silently fails. Wrap with `IF(ISBLANK(x), false, CONTAINS(x,"..."))`.
- Picklist fields in formulas need `TEXT()`.
- To discover exact values for anything unclear: ask the user to add that one element in Flow Builder, then `sf project retrieve start -m Flow:<name>` and copy it.

## Voice runtime behaviour
- **Never play a prompt or End Call after a caller who has hung up.** Call is COMPLETED -> "PlayPrompt action cannot run for the current call status (CallStatus=COMPLETED)". Fault paths do not catch it and the entire pending transaction (Contact Request + routing) is rolled back.
  Put a Get Records VoiceCall + Decision `CallStatus != COMPLETED` before any post-recording prompt / End Call. `CallEndDateTime` is populated with the call START time while active - do not test it for null.
- If the flow ends and the call is still connected, the caller drops into queue music: End Call is needed for callers who talk to the recording limit.
- Capture Voice Message ends on hang-up or max duration only (key-press end planned R266). The recording file shows up when the call ends (~2 s later).
- Fault paths can hide problems: leave them off End Call / status lookups so errors reach the admin by email.
- Save an Omni flow Active before linking; flow errors are emailed to the admin with element name and all inputs.

## Objects / fields
- Callback requests: `ContactRequest` (`IsCallback`, `IsPreviewCallback`, `WhatId` = Related To, `PreferredPhone`, `PreferredChannel`, `AvailableCallbackAttempts`, `DelayBetweenCallbackAttempts`, `RequestReason` picklist, `RequestDescription`).
  Prefix of VoiceCall Ids is `0LQ`.
- `VoiceCall.Contact__c` (SDO custom) is the Contact link. `VoiceCall.RelatedRecordId` is polymorphic: in the SDO it holds the Case; for outbound callback calls it held the **Contact** in both test orgs (the Help doc says Contact Request). Putting a Contact there makes the Case Details panel show "isn't Case record".
- Request Reason picklist values (afcc): Account, Billing, Case, General, Order, Product, Other (default Account - an unchanged "Account" means the summary flow did not run).
- Native Voice detection: use a real call (`VoiceCall.VendorType='NativeVoice'`), not the PSL. Voice routing config is not in `VoiceVendorLine`/`ContactCenterChannel`; ask the admin which flow the number uses.

## Prompt Builder
- New template from metadata is inactive until `<activeVersionIdentifier>` = the version's `<versionIdentifier>` ("[PR0000] No active template version").
- Standard template exists: `native_voice__VoiceMessageSummaryPrompt` (type `native_voice__voiceMessageSummary`; managed, cannot be retrieved). Action signature: input `Input:Transcript` (required), optional `outputLanguage`, `isPreviewOnly`, `GenAiPromptTemplateVersionId`; output `promptResponse`.
- A template referenced by an active flow/any old version cannot be updated by deploy; create a new one and repoint.
- List templates: `sf api request rest "/services/data/v68.0/einstein/prompt-templates?pageSize=200"`.

## Setup/metadata
- ServiceChannel for Contact Requests: copy the shape of `sfdc_phone` (`relatedEntityType=ContactRequest`).
- Queue members: `<queueMembers><users><user>..</user></users></queueMembers>` placed before `queueRoutingConfig`. Voice-only/contact-center-mapped queues cannot accept member changes via metadata.
- `AgentforceContactCenterVoiceFlowPermSet` requires the Cloud Integration User license (integration user), not a human builder.
- Help article pages render only in a browser (WebFetch returns a shell); get the text from a saved PDF.
- Heredocs inside the CLI tool can be mangled; write helper scripts to a file and run them.
- Latency: summary = backup path ~1 min after the request is created; a faster path is skipped when the transcript is not ready (by design).
- **End Call times out after the timeout length (default 1 Day) and emails an error ~24 h later** ("The 'End_Call' action timed out", interview duration 86,400+ s). The call itself disconnects fine; the paused interview never receives a "completed" resume because the call is gone.
  Fix (in the example flow and the renderer's output): End Call `offset=5`, `offsetUnit=Minutes`, `timeoutPathUsage=EnableTimeoutPath` with `timeoutConnector` -> the flow end element. Other async actions (Play Prompt, Capture) resume normally and keep the 1-day default.
  Applied to `AFCC_Callback_Flow` in both test orgs; not yet re-tested with a call (watch for the absence of the email the next day).

## Second-org run (Sumr26_AFCC, Nov 2026) - what held up
- Audit script, pre-flight questions, channel/queue templates, `render_callback_flow.py` (voicemail off, then on; contact link via `Contact__c`) and the summary flow + prompt template all deployed without edits.
  The prompt template asset deployed active as is (its `activeVersionIdentifier` was accepted in a different org).
- Phase 1 fixes needed there: no ContactRequest service channel, no callback queue, Callback channel missing from "All - Available".
- Phase 2 tests A-D passed first time with the rendered flow. Phase 3 tests passed (hang-up and past-the-limit).
- Summary latency differed: the fast "run asynchronously" path completed ~7-8 s after the request was created (transcript was ready); in the first org the 1-minute backup path did the work (~60 s). Plan for either.
- Total call length is ~60-65 s for the voicemail path (greeting + offer + leave-message prompt ~25-30 s, 30 s recording, confirmation). Trim prompt wording or lower the recording limit if that is too long.



## Added from the Nov 2-6 build history (recovered from the session transcript, Nov 17 2026)
- **Misleading symptom:** a hand-made voice action that does not match Flow Builder's XML fails with "can't find the ... action" and reads like a missing permission/license. The first wrong lead in afcc was a missing permission set (`AgentforceContactCenterVoiceFlowPermSet`, which also needs the Cloud Integration User license). The cause was the XML shape (see "Flows - authoring"). Fix the XML before chasing permissions.
- **`NativeVoicePsl` = 0 seats / Disabled is a false negative** (afcc had working Native Voice calls with that PSL state). Only a real inbound `VoiceCall` (`VendorType='NativeVoice'`) plus a `VoiceCallRecording` proves voice works.
- **Fault paths do not save a post-hang-up prompt.** In afcc, v3 (fault paths on every action) failed exactly like v2 (`PlayPrompt ... CallStatus=COMPLETED`) and the Contact Request was rolled back both times. Only guarding the prompt with the call-status check works.
- **Transcript text contains literal `<br>`** between lines. Replace with line breaks (`SUBSTITUTE(text, "<br>", BR())`) before writing it to Request Description; the summary flow asset does this.
- **Summary guard pitfall:** a "Needs Summary?" check using `CONTAINS` on an empty Request Description returned null and skipped BOTH the fast and the backup path with no error (request never filled). Treat an empty description as "not summarized". A request created while a broken flow version was active is never retried; backfill it by hand.
- **Request Reason stuck on the default** means the summary flow failed; one real cause was `[PR0000] No active template version`.
- **"Voice Call On Create" flow state differs per org:** inactive in afcc, active in the WEMTFID org. The audit reports it; ask before changing it.
- **Voice Call page contact card overlap (UNRESOLVED, cosmetic, SDO only):** the card is the demo component `SDO_Service_cqb_ContactHighlight` on page `SDO_Service_Voice_Call_Default` (field list `AccountId Email Phone Activity_Indicator__c`). Contact compact layouts do not control it. In afcc the Email field was removed from that list (old copy of the page kept as `docs-flexipage-voicecall-backup.xml`); overlap remained. Untried: widen the left column in Lightning App Builder. Before touching a compact layout, record the original primary assignment: changing it affects every Contact page.
- **Org IDs:** users often quote the 15-character ID; confirm the 18-character one with the CLI and a query (afcc = <18-char-org-id>). Do not rename or remove a CLI alias while a background audit uses it.
- **Org-specific facts (do not reuse):** afcc Automated Process user <automated-process-user-id>; test caller <test-caller-number> (a test contact contact); test number <voice-number>; afcc queue renamed from "Voicemail Callbacks" to "Callbacks" (developer name stayed `Voicemail_Callbacks`).
