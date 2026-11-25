# Phase 2 - Configure the callback (queued callback via IVR)

Goal: when no rep is available the caller can request a callback; a Contact Request is created, linked to the voice call, routed to the callback
queue, and a rep later accepts it in Omni-Channel and the system dials the customer.

Doc option used: **Queued callback through an Omni-Channel flow** (IVR). Other options in the Help doc (web form, Agentforce Voice) are NOT built here.
Scheduled callbacks and a separate preview/auto-dial switch are not part of v1 (planned for v2). Preview vs auto-dial for the IVR is set once with `preview_callback` in `cfg.json`.

## 2.1 Decide with the user (AskUserQuestion, give a recommended default)
| Decision | Example (afcc) | Notes |
|---|---|---|
| Flow name | `AFCC Callback Flow` / `AFCC_Callback_Flow` | Do not modify the user's existing voice flows |
| When is the callback offered? | No reps online for the live-call queue | Condition is a Decision after Check Availability; can be changed to operating hours, estimated wait time (`estimatedWaitTime`), queue size (`queueSize`) |
| Caller experience | Offer a choice: press 1 callback, press 2 wait in queue | Alternative: create the callback automatically |
| Live-call queue | `General Voice` (`SDO_Service_Voice_Call`) | Where calls go when reps are online or the caller waits |
| Callback queue / channel | `Callbacks` / `Callback` | From Phase 1 |
| Contact Request fields | Preview = true, attempts = 3, delay = 15 min, Preferred Channel = Phone | |
| Personalize greeting by Contact match? | Yes (optional) | Contact matched by `Phone` equals caller number |

## 2.2 Flow design (in order) - matches the Help doc steps
Variables (Text): `recordId` (input), `CallerName`, `CallbackNumber`, `CallerPhoneNumber`, `CallerContactId`, `contactRequestId`.

1. **Get Records VoiceCall** (Id = `recordId`, first record) -> store `FromPhoneNumber` in `CallerPhoneNumber`.
2. **Get Records Contact** (Phone = `CallerPhoneNumber`) -> `FirstName` -> `CallerName`, `Id` -> `CallerContactId` (optional personalization).
3. **Decision "Contact Found?"** -> **Update Records VoiceCall** (Id = `recordId`): set **`Contact__c`** = `CallerContactId` only.
   *Do not set `RelatedRecordId` to the Contact*: the Case Details panel reads that field and shows "isn't Case record". Leave it empty; Salesforce sets it itself on outbound callback calls (observed: the Contact; do not overwrite).
4. **Play Prompt "Welcome"** (Message, en-US, voice profile e.g. Juniper) - may use `CallerName`.
5. **Check Availability for Routing**: Routing type Queue-based, service channel Phone, queue = live-call queue, **Return output = Return all** (stored as `selectedOutputs = GET_ALL`). Outputs: `onlineAgentsCount`, `queueSize`, `estimatedWaitTime`.
6. **Decision "Agents Online?"**: `onlineAgentsCount > 0` -> **Route Work** the *voice call* to the live queue (end). Default -> step 7. *This is the "trigger" condition users may change.*
7. **Play Prompt "Offer Callback"** with DTMF: user response settings ON, response values `1,2`, min/max input length `1`. Output name referenced in the Decision: `Offer_Callback.dtmfInput`.
8. **Decision "Caller Choice"**: `dtmfInput = 1` -> callback branch; default -> Route Work voice call to live queue.
9. (Callback branch, simplified) **Assignment**: `CallbackNumber = CallerPhoneNumber`. (Optional, later: confirm/enter a different number via DTMF.)
10. **Create Records ContactRequest**: `IsCallback=true`, `WhatId`(Related To) = `recordId`, `PreferredPhone` = `CallbackNumber`, `PreferredChannel`=Phone, `IsPreviewCallback`, `AvailableCallbackAttempts`, `DelayBetweenCallbackAttempts`, `RequestDescription`. Store ID in `contactRequestId`.
11. **Route Work**: record = `contactRequestId`, service channel = Callback, queue = callback queue.
12. **Play Prompt "Callback Confirmation"** then **End Call**. (Phase 3 changes this to be conditional - see lessons: never prompt after the caller hung up.)

**Generate it, don't hand-copy.** Write `cfg.json` (keys in `scripts/render_callback_flow.py --help`; Ids: `SELECT Id FROM Group WHERE Type='Queue' AND Name='<label>'`, `SELECT Id FROM ServiceChannel WHERE DeveloperName='sfdc_phone'`) and run:
`python3 scripts/render_callback_flow.py --config cfg.json --out force-app/main/default/flows/<ApiName>.flow-meta.xml --voicemail off --contact greeting`
For Phase 2 use `--voicemail off` (callback only); for the final flow rerun with `--voicemail on`. `--contact none|greeting|link` controls the Contact lookup / `Contact__c` link (link is SDO-only; ask where a standard org should store the contact).
Then `sf project deploy start -o <alias> -m Flow:<ApiName> --dry-run` and deploy. The script's source flow is `assets/examples/AFCC_Callback_Flow.afcc-example.flow-meta.xml` (afcc values; do not deploy it to another org).

### Authoring rules (from experience)
- Hand-written voice actions are rejected ("can't find the action") unless they match what Flow Builder writes: `isWaitUntilCompleted=true`, `offset=1`, `offsetUnit=Days`, `timeoutPathUsage=DisableTimeoutPath` (for Play Prompt / Capture / End Call), `recordId` as `<stringValue>{!recordId}</stringValue>`, no `versionString` on Check Availability. **When unsure of a value, ask the user to add that one element in Flow Builder, then retrieve the flow and copy the exact XML** (this is how `GET_ALL` was found).
- Unknown references (e.g. a Play Prompt output name) only fail on an Active deploy or `--dry-run` of an Active flow: probe with dry-runs.
- Deploy the flow Active; a flow must be active to be linked to the number.

## 2.3 Link the flow to the number (manual UI)
Setup > Communication Channels > All Channels > open the voice channel > Omni-Channel Routing > Edit > Routing Type = **Omni-Flow**, Flow Definition = the new flow, select a fallback queue > Save.
(Existing flows stay untouched; to roll back, point the number at the previous flow.)

## 2.4 Related Records / layout
The Help doc ends with: edit the *Voice Call* page layout to include the **Related Record** field so reps can open the Contact Request from an outbound callback voice call.
Check first: `sf project retrieve start -m "Layout:VoiceCall-Voice Call Layout"` and look for `<field>RelatedRecordId</field>`. In the afcc SDO the standard Voice Call layout already contains it (nothing to change). If missing, offer to add it (Object Manager > Voice Call > Page Layouts, or edit the layout XML). Contact on the call is `Contact__c`; do not use Related Record for it.

## 2.5 TEST (offer before Phase 3)
- **A - reps online:** go online (`All - Available`), call -> call rings the rep through the live queue.
- **B - no reps online, press 1:** go offline, call, press 1 -> Contact Request exists (`WhatId` = call), `IsCallback`, in the callback queue; hears confirmation; call ends.
- **C - press 2:** waits in the live queue.
- **D - accept the callback:** go online with a status that includes Callback; accept the request in the Omni-Channel utility -> preview shows the details, rep clicks to dial the customer (US number).
- Check: VoiceCall `Contact__c` set for a matching contact; Case Details panel does not show an error.
Debug: a failing flow emails the admin (error element + all input values). Common: wrong picklist/enum value, missing output reference.
