---
name: afcc-queued-callback-ivr
version: 1.3
description: Build an in-queue callback IVR for Salesforce Voice (Agentforce Contact Center, Native Telephony) that holds the caller's place in line. At the start of the call the caller hears a greeting with the estimated wait time and place in line, then chooses a callback (same number, or a different number that is read back and confirmed) or to stay on the line. A callback becomes a Contact Request in its own queue that shares the voice calls' routing configuration, so callbacks and inbound calls are served in arrival order across both queues. Use when asked to set up queued callbacks, in-queue callbacks, "keep my place in line", callback IVR, Omni-Channel voice flow with Play Prompt / DTMF / Route Work, or to read wait time and queue position to a caller.
---

# Queued (in-queue) callback IVR - holds the place in line

Builds the Omni-Channel flow **Queued Callback IVR** and wires it to a phone number. Tested in an SDO org (BWAMIDOOctober2026, Dec 2026). What was and was not verified is listed at the end: read it before you promise anything to a customer.

## What the caller experiences
1. Greeting (by first name if their phone matches a Contact) + **estimated wait time** + **place in line** (queue size + 1).
2. "To receive a callback and keep your place in line press 1. To stay on the line press 2."
3. **2 (or no key)** -> the call is routed to the voice queue (Route Work).
4. **1** -> "press 1 to use the number you are calling from, press 2 to enter a different number".
   - Different number: the caller keys 10 digits, hears them read back slowly, digit by digit ("press 1 if correct, 2 to enter again"). **One** second attempt is allowed; if it is not confirmed (or not 10 digits) the caller hears a goodbye and the call ends: no Contact Request is created.
5. A **Contact Request** is created (IsCallback, preferred phone, preview mode, attempts, delay), routed to the **callback queue** on the **Contact Request service channel**, then a confirmation prompt and End Call.
6. All prompts carry SSML `<break>` pauses (Salesforce Voice supports only `<break>` and `<phoneme>`: pauses, no speed control).

## Why it holds the place in line (the design - do not skip)
Omni-Channel orders waiting work by the priority fields on the pending routing record, **not by queue**. When a rep frees up it looks across **all** queues the rep belongs to and pushes the best item. The order is: routing priority (the queue's routing configuration), then secondary priority, then TargetAcceptDateTime, then request time (oldest first).
- Voice calls and callbacks are different objects, so they need **different queues** (one object type per queue; a Contact Request needs its own service channel).
- Give **both queues the same routing configuration** (same priority number, nothing else set: no secondary priority, no accept-by date). They then tie on everything except request time, so the oldest request is pushed first **across both queues, as one list**.
- The callback is offered at the **very start of the call**, so its request time is about the time the caller would have joined the line anyway. That is why "keeps the place" holds. If you offer callbacks **later** (while the caller waits), this stops being true **unless** you stamp the time the caller entered the flow and pass it as Route Work **`requestedDateTime`** on the callback. That is the design of skill **`afcc-inqueue-callback-experience`** (a second flow, run by Set In-Queue Experience, loops hold music and the callback offer; read it for the syntax of calling the second flow and of passing the date/time as TEXT).
- The routing configuration for callbacks must use **Percentage of capacity = 100** and routing model Most Available or Least Active (External Routing is not supported by Native Voice).
- The rep needs capacity on each item's channel, and a presence status that includes **both** the Phone and the Contact Request channels (for example "Phone & Callbacks - Available"). A rep who is full on one channel is skipped for that channel's items; skipped items keep their place.
See skill `afcc-callback-routing-design` for the full ordering rules, the caveats, and what to do if you want a different behavior.

## Prerequisites
- Salesforce Voice (Native Telephony) working: a real inbound call creates a `VoiceCall` with `VendorType = NativeVoice`. A provisioned number and a voice channel (Setup > Communication Channels).
- Enhanced Omni-Channel enabled. `sf` CLI authenticated to the org, Python 3, admin rights. The builder needs the voice flow actions (Agentforce Contact Center Admin permission set).
- API 68 project: `sourceApiVersion` **68.0** in `sfdx-project.json` (the flow uses `<ends>`, which is invalid below 68; a 66.0 project fails with "Property 'ends' not valid in version 66.0").
- **Always pass `-o <alias>` to every `sf` command.** On Windows run `sf` from PowerShell (a Python helper using `subprocess` cannot find `sf`; use `sf.cmd`).

## Steps

### 1. Inspect the org (read only)
```
sf data query -o <alias> -q "SELECT Id, DeveloperName, MasterLabel, RelatedEntity FROM ServiceChannel"
sf data query -o <alias> -q "SELECT Queue.Id, Queue.DeveloperName, Queue.Name, Queue.QueueRoutingConfigId FROM QueueSobject WHERE SobjectType = 'ContactRequest'"
sf data query -o <alias> -q "SELECT Id, DeveloperName, CapacityPercentage, CapacityWeight, RoutingModel, RoutingPriority FROM QueueRoutingConfig"
sf data query -o <alias> -q "SELECT Group.DeveloperName, UserOrGroupId FROM GroupMember WHERE Group.Type = 'Queue'"
sf data query -o <alias> -q "SELECT Id, DeveloperName, MasterLabel FROM MessagingChannel"      -- the voice channel (messagingChannelType PstnVoice)
```
Find: the Phone channel (`sfdc_phone`, entity VoiceCall), a channel whose entity is **ContactRequest** (create one in step 3 if missing), the **voice queue** and its routing configuration, whether a callback queue already exists.

### 2. Decide and collect the Ids
Write `cfg.json` (keys in `scripts/render_flow.py` header): live queue Id/label (where inbound calls go), callback queue Id/label, phone channel Id, callback channel dev name/label, optional voice profile, language, attempts (1-5), delay (0-10080 minutes), `preview` (true = rep clicks to dial; false = automatic dial), `stamp_callback_type`.
Ask the user these three business questions, with the recommended default:
- Offer the callback to **every** caller (default, simplest, good for demos) or only when the wait is long? (Add a Decision on `Check_Availability_for_Routing.estimatedWaitTime` / `queueSize` after the greeting; the unit of `estimatedWaitTime` is assumed to be seconds and is unverified.)
- Preview callback (rep clicks to dial) or automatic dial when the rep accepts? (`IsPreviewCallback`.)
- Set `Callback_Type__c = Queued Callback` for reporting? (Needs the picklist field on ContactRequest: see skill `afcc-scheduled-callback-scheduler`, `assets/.../Callback_Type__c.field-meta.xml`. The picklist is **restricted** to `Queued Callback` and `Scheduled Callback`: there is no "In Queue Callback" value, `Queued Callback` is the in-queue type. Our live flow stamps it.)

### 3. Create what is missing (metadata)
- **Service channel for Contact Requests**: `assets/serviceChannel.serviceChannel-meta.xml.template` (`relatedEntityType` ContactRequest). Deploy as `force-app/main/default/serviceChannels/<DevName>.serviceChannel-meta.xml`.
- **Callback queue**: `assets/queue.queue-meta.xml.template` with `queueSobject ContactRequest`, members (users go before `queueRoutingConfig`), and `queueRoutingConfig` = **the same routing configuration the voice queue uses**. Do NOT add VoiceCall to this queue. Voice queues mapped to a contact center cannot take member changes by metadata: add members in Setup for those.
- Presence status that includes the Phone channel **and** the callback channel.
- Add the callback queue's members. An empty queue is the classic silent failure: the Contact Request is created and nobody ever sees it.

### 4. Render, validate, deploy the flow
```
py -3 scripts/render_flow.py --config cfg.json --out force-app/main/default/flows/Queued_Callback_IVR.flow-meta.xml
sf project deploy start -o <alias> -m Flow:Queued_Callback_IVR --dry-run --wait 10
sf project deploy start -o <alias> -m Flow:Queued_Callback_IVR --wait 10
```
The flow deploys **Active** (it must be active to be linked to a number). Every deploy creates a new version; old versions stay. A dry-run of an active flow also validates action output references.

### 5. Link the flow to the number
Setup > Communication Channels > the voice channel > Omni-Channel Routing > Edit > Routing Type **Omni-Flow**, Flow Definition = the flow, fallback queue = the voice queue. Or by metadata (retrieve first, keep a backup):
```
sf project retrieve start -o <alias> -m "MessagingChannel:<VOICE_CHANNEL_DEV_NAME>"
```
and change the file to `sessionHandlerType` **Flow**, `sessionHandlerFlow` **Queued_Callback_IVR**, keep `sessionHandlerQueue` as the fallback queue, then deploy it. Roll back by restoring `sessionHandlerType` Queue.

### 6. Test (a human must place the calls)
- **A** Rep online ("Phone & Callbacks - Available"): call, press 2 -> the call rings the rep.
- **B** Press 1, press 1 (same number) -> a Contact Request exists (`IsCallback`, `PreferredPhone` = the caller, in the callback queue, a PendingServiceRouting row), the caller hears the confirmation and the call ends. The rep gets the callback in the Omni-Channel utility, accepts, and dials (preview) or is dialed (automatic).
- **C** Press 1, press 2, key 10 digits, confirm with 1 -> `PreferredPhone` = +1 + the digits.
- **D** Press 1, press 2, enter digits, press 2 (wrong), enter again, press 2 again -> goodbye, call ends, **no** Contact Request.
- **E** Ordering: put two inbound calls and a callback in line with the same priority and check the order they are pushed (`SELECT WorkItemId, RoutingPriority, SecondaryRoutingPriority, TargetAcceptDateTime, CreatedDate FROM PendingServiceRouting`).
A failing flow emails the admin the failing element and all inputs.

## Gotchas (hard-won)
- **Hand-made voice actions must match what Flow Builder writes**, or deploy says "can't find the ... action" (it reads like a missing permission, it is not): `playPromptAsyncAction` with `isWaitUntilCompleted true`, `offset 1`, `offsetUnit Minutes`, **the timeout path ENABLED** (`timeoutPathUsage EnableTimeoutPath` and a `timeoutConnector` to the same element as the normal connector), `recordId` as `<stringValue>{!recordId}</stringValue>`. Do not edit the template's action shape; to learn a new shape, add the one element in Flow Builder, retrieve the flow, copy the XML.
- `checkAvailabilityForRouting`: `selectedOutputs` = **`GET_ALL`** ("Return all"); `ALL` fails at runtime. Outputs used: `estimatedWaitTime`, `queueSize`, `onlineAgentsCount`. For a call that is **already in the queue** use the separate action `getQueueStatusAction` ("Get In-Queue Status", input `recordId`, outputs `queuePosition` where 1 = next, and `estimatedWaitTime` documented in **seconds**); see `afcc-inqueue-callback-experience`.
- A Play Prompt that collects keys needs `userResponseSettings true`, **`responseValues` not empty** (for free digits use `0,1,2,3,4,5,6,7,8,9`; blank fails deploy with "You must specify a value for the ... Response Values parameter") and min/max input length (single key = 1/1, a US number = 10/10). The key pressed is `<PromptName>.dtmfInput`.
- Keyed-in numbers: only US 10 digits are handled (the flow adds +1). Anything else falls to the retry/goodbye path.
- **Never play a prompt or End Call after a caller who hung up**: the whole transaction (Contact Request + routing) rolls back ("PlayPrompt ... CallStatus=COMPLETED"). Here every prompt follows a key press the caller just made, so it is safe; if you add a prompt after a long wait, guard it with a Get Records VoiceCall + Decision `CallStatus != COMPLETED`.
- End Call uses `offset 5`, `Minutes`, with the timeout path enabled (the default 1 Day timeout sends an error email 24 hours later even though the call ended fine).
- Top-level flow elements must be grouped (all `actionCalls` together, all `decisions` together...) or deploy fails "Element ... is duplicated at this location".
- SSML: only `<break time="0.5s"/>` (max 3 s) and `<phoneme>` are supported. In flow XML the tag is escaped (`&lt;break time="0.7s"/&gt;`); inside a formula string literal the quotes are escaped with a backslash.
- Do not set `VoiceCall.RelatedRecordId` yourself: Salesforce sets it to the Contact Request on the outbound callback call.
- The `Get_Contact` greeting matches `Contact.Phone` to the caller number exactly (E.164 vs formatted numbers often do not match); a miss just gives the generic greeting.
- Queue deleted/renamed later? The flow stores the queue **Id**: re-render and redeploy the flow if the queue is recreated (a deleted queue makes Route Work fail).

## Verified vs not verified (Dec 2026)
Verified: the flow passes dry-run and deploys Active in the org, the channel switches to it by metadata, the template (as of 1.1) rendered back to the deployed flow byte for byte (ignoring line endings), the queue/priority design. Since 1.2 the template differs from that deployed flow only by the timeout paths on the prompts (a dry-run of the rendered flow passes; the active flow in the test org still has the older shape).
**Not verified on a live call:** the whole call path, the keypad number entry and read-back, the spoken wait time and place in line (**estimatedWaitTime unit assumed to be seconds**), the SSML pacing (the 0.5 s digit pause is a first guess), and the actual push order of callbacks vs calls. Test (step 6) before presenting it as done.

## Not in this skill (ideas discussed)
Callback offers **while the caller waits** with hold music and the original place in line (see `afcc-inqueue-callback-experience`, built after this skill), voicemail on the callback (see skill `afcc-callback-voicemail-setup`), scheduled callbacks (see `afcc-scheduled-callback-scheduler`), reporting, routing the callback to the rep who handled the call (`afcc-callback-routing-design`).

## Changes in 1.3 (Dec 2026)
The callback offer and the number choice prompts carry **Input Value Length 1** (`inputValueLength` 1, with min and max 1) as in the active flow in the test org, so one key press completes the prompt. Not tested on a live call whether it makes the response instant.

## Changes in 1.2 (Dec 2026)
**Every Play Prompt has a timeout path** (offset 1 minute, enabled, the timeout connector goes to the next node): a prompt that waits for a key press ends when nobody presses anything and the flow continues down its default branch; a message that is only played moves on instead of waiting up to a day. `End Call` already had one (5 minutes). Do the same for every prompt you add by hand, and for hold music (see `afcc-inqueue-callback-experience`).

## Changes in 1.1 (Dec 2026)
Pointers to `afcc-inqueue-callback-experience`; the Callback Type picklist is restricted (`Queued Callback` is the in-queue value); `getQueueStatusAction` for calls already in the queue; the lesson that anything handed to another flow as an input must be text (a DateTime merged directly into text becomes local, minute-only text; use `TEXT()`); an active flow cannot be deleted by metadata.
