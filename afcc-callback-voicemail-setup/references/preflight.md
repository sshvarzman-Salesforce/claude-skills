# Pre-flight: what to collect before touching an org

Ask the user for these (AskUserQuestion; offer the example as the recommended default). Write the answers into a `cfg.json` used by
`scripts/render_callback_flow.py` and into the task list. Do not start Phase 1 fixes until the "Must have" items are answered.

## Must have
| Item | Why | Example (afcc) |
|---|---|---|
| Org alias, org ID, username (confirm with the user) | Every command uses `--target-org`; avoids changing the wrong org | `afcc` / <org-id> / <builder-username> |
| Is this a Salesforce demo org (SDO) or a standard org? | SDO has `Contact__c`/`Case__c` on VoiceCall, SDO flows, queue names; standard orgs do not | SDO |
| Native Voice already provisioned and a number claimed? | Nothing works without it (manual / Salesforce provisioning) | Yes, number <voice-number> |
| Which Omni-Channel flow does the number use today? | You will add a new flow and re-point the number later; never overwrite the current one | `Inbound_Voice_Calls_Route_to_Agntforce_Voice_Agent` |
| Is a person available to place test calls, and from which number? | Tests need a human with a phone (US numbers only for callbacks) | User's mobile <test-caller-number> |
| Who is the rep that will accept callbacks (username) and which presence status will they use? | Queue membership + presence status must include the Callback channel | <builder-username> / "All - Available" |

## Names and choices (ask; propose defaults)
| Item | Config key | Example |
|---|---|---|
| New flow label / API name | `flow_label` / file name | AFCC Callback Flow / `AFCC_Callback_Flow` |
| Live-call queue (label, Id) | `live_queue_label`, `live_queue_id` | General Voice / `SELECT Id FROM Group WHERE Type='Queue' AND Name='General Voice'` |
| Callback queue: reuse, rename or create (label, developer name) | `callback_queue_label`, `callback_queue_id` | Callbacks (`Voicemail_Callbacks`) |
| Callback service channel (developer name, label) | `callback_channel_devname`, `callback_channel_label` | Callback |
| Voice channel Id (`sfdc_phone`) | `phone_channel_id` | `SELECT Id FROM ServiceChannel WHERE DeveloperName='sfdc_phone'` |
| Routing configuration: reuse or create | (queue metadata) | Default AFCC config (Most Available, 100%) |
| When to offer the callback | edit the `Agents_Online` decision | no reps online (alternatives: operating hours, `estimatedWaitTime`, `queueSize`) |
| Caller choice or automatic callback | flow design | press 1 callback / 2 wait |
| Preview callback, attempts (1-5), delay between attempts (max 10,080 min) | `preview_callback`, `callback_attempts`, `callback_delay_minutes` | true, 3, 15 |
| Greet by name (match Contact by phone)? Store the contact on the VoiceCall? Which field? | `--contact none/greeting/link`, `contact_link_field` | greeting + link, `Contact__c` (SDO only) |
| Voicemail: yes/no, max seconds, voice profile, language | `--voicemail on/off`, `max_recording_seconds`, `voice_profile`, `language` | on, 30, Juniper, en-US |
| Summary prompt template: standard `native_voice__VoiceMessageSummaryPrompt` or custom (name, categories) | template asset | custom `AFCC_Voicemail_Reason_Summary` (Account/Billing/Case/General/Order/Product/Other = Request Reason picklist) |
| Voicemail by email (later)? needs a verified org-wide email address | optional | not built |

## Tell the user up front
- What will be created (flows, queue/channel/template) and that existing flows/pages are not modified.
- Manual steps they must do in Setup UI: link the flow to the number (Communication Channels), presence statuses if not done by metadata, enabling recording/transcription if off.
- Not in v1: scheduled callbacks, a separate dial-mode flow, confirm/enter-a-different-number, voicemail by email.
- Test calls cost a few minutes each; plan 6-8 calls for Phase 2-4.

## Run the audit
`python3 scripts/audit_org.py --org <alias> --user <builder username> --settings` (read-only; PASS/FAIL/WARN/INFO per checklist item).
