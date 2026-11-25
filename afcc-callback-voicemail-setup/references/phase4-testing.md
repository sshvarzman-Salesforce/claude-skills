# Phase 4 - Final testing and handover

Run each test with the user (they place the call), then verify with queries. Record result + evidence in a table for the user.

| # | Scenario | User does | Expected | Verify (afcc example queries) |
|---|---|---|---|---|
| T1 | Reps online | Go online (`All - Available`), call | Call rings the rep via the live queue | `VoiceCall` newest: DisconnectReason / owner; no ContactRequest |
| T2 | No reps, wait | Offline, call, press 2 | Waits in the live queue | VoiceCall, no ContactRequest |
| T3 | No reps, callback + message, caller hangs up | Offline, call, press 1, speak ~10 s, hang up | ContactRequest created, routed to callback queue; no error email | `SELECT Name, WhatId, IsCallback, PreferredPhone, OwnerId, CreatedDate FROM ContactRequest ORDER BY CreatedDate DESC LIMIT 1` |
| T4 | Same but stay on the line past the limit | press 1, keep talking > max duration | Confirmation prompt then the call disconnects (`DisconnectReason='Flow Disconnected'`) | `SELECT Name, CallStatus, DisconnectReason, CallEndDateTime FROM VoiceCall ...` |
| T5 | Summary | After T3/T4 wait ~1-2 min | Request Reason = a picklist value; Description = summary + transcript | `SELECT RequestReason, RequestDescription, CreatedDate, LastModifiedDate FROM ContactRequest ...` |
| T6 | Recording | Open the voice call | Call Audio Player plays the message | `SELECT VoiceCallId, DurationInSeconds, RecordingStartTime, UploadDateTime FROM VoiceCallRecording ...` |
| T7 | Rep callback | Rep (status includes Callback) accepts the request in the Omni-Channel utility | Preview shows summary; rep dials the number (US) | Outbound `VoiceCall` (CallType Outbound) exists with `RelatedRecordId` = the **Contact** (observed in both orgs; the Help doc says Contact Request - verify in the target org) |
| T8 | Contact link | Call from a number that matches a Contact | Voice call shows the Contact; Case Details panel shows no error | `SELECT Contact__c, RelatedRecordId FROM VoiceCall ...` (RelatedRecordId must NOT be a Contact) |

If anything fails: ask for the admin's flow error email (it names the element and shows every input value); check `references/lessons.md`.

## Cleanup and handover
- Remove temporary diagnostics (e.g., a "VM flow diag" Task element) and delete the test records they created.
- List unused objects created while experimenting (channels, queues, draft flows) and ask before deleting.
- Give the user: the flow names + active versions, queue/channel/routing names, the number->flow link, how to change the callback trigger condition, and the "later" list
  (planned for v2: scheduled callbacks and a separate dial-mode flow; not built: confirm/enter a different callback number, voicemail by email, personal voicemail boxes are not supported).
- Keep local backups of previous flow versions; versions remain in the org and can be re-activated in Flow Builder.

## Results recorded in the Sumr26_AFCC run (Nov 6, 2026)
Evidence is from VoiceCall / ContactRequest / VoiceCallRecording records unless noted "user-reported".
| Test | Result | Evidence |
|---|---|---|
| T1 reps online | PASS | VC-36 inbound, owner = the rep, Contact set |
| T2 press 2, wait | PASS (user-reported) | no separate record to prove it |
| T3 callback + message, hang up | PASS | VC-40 -> request 00000002 (Billing, summary + transcript) |
| T4 past the limit, confirmation then disconnect | PASS | VC-44 -> request 00000004 (Order); recording 30 s; `DisconnectReason = Flow Disconnected` ~7 s after the recording ended (End Call with the 5-minute timeout path worked); summary updated 4 s after creation. (Earlier VC-43 was inconclusive because the caller hung up first.) |
| T5 summary | PASS | Reason set from picklist, Description = summary + line-broken transcript, updated 7-8 s after create (fast path) |
| T6 recording | PASS | VoiceCallRecording rows 8-44 s |
| T7 rep callback | PASS (with one failed dial) | outbound VC-39, VC-42 completed; VC-41 ended SYSTEM_ISSUE after 0 s (retry worked) |
| T8 contact link | PASS | inbound calls have `Contact__c`, `RelatedRecordId` null |

