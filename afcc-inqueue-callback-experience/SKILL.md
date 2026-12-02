---
name: afcc-inqueue-callback-experience
version: 1.5
description: Build the in-queue experience for Salesforce Voice (Agentforce Contact Center, Native Telephony) with a callback offer that keeps the caller's ORIGINAL place in line, at any moment of the wait. A main Omni-Channel flow stamps the time the caller entered, offers a callback at the start, then runs the Set In-Queue Experience node (which calls a second Omni-Channel flow) and Route Work. The in-queue flow loops every few minutes - Get In-Queue Status (position + estimated wait), a spoken callback offer (press 1), hold music (Play Prompt, Media) - and a callback creates a Contact Request routed with Route Work requestedDateTime = the entry time. Explains exactly how to call the second flow, how to pass inputs (flowParametersJson), and how to convert the entry date/time to TEXT and back. Use for in-queue experience flows, mid-call callback offers, hold music loops, Set In-Queue Experience / inQueueFlowAction, Get In-Queue Status / getQueueStatusAction, passing a DateTime into another flow, or Route Work requestedDateTime.
---

# In-queue experience with callbacks that keep the original place in line

Two Omni-Channel flows (process type `RoutingFlow`), tested together in an SDO org (BWAMIDOOctober2026, Dec 2026). Read **Verified vs not verified** at the end before promising anything to a customer.

Companion skills: `afcc-queued-callback-ivr` (the simpler version: the callback is offered only at the start), `afcc-scheduled-callback-scheduler`, `afcc-callback-routing-design` (queue and priority rules).

## What the caller experiences
1. **Main flow:** greeting (by first name when the phone matches a Contact) + estimated wait + place in line, then "press 1 for a callback and keep your place in line, press 2 to stay on the line". Pressing 1 runs the callback steps (same number / different number read back, one retry) - unchanged from `afcc-queued-callback-ivr`.
2. Press 2 or nothing: **Set In-Queue Experience** starts the in-queue flow, then **Route Work** puts the call in the voice queue.
3. **In-queue flow, while the call waits** (the **first** message reads the wait time and place in line and says "please stay on the line", because the caller has just heard the callback offer in the main flow; the offer "press 1" is added from the second message on) (an **endless loop**: it only ends when the caller presses 1 or an agent takes the call, because a caller may wait as long as the queue needs): "Thank you for holding. The estimated wait time is about N minutes. You are number P in line. To receive a callback and keep your place in line, press 1. Otherwise please stay on the line." then **hold music for 2 minutes**, then again.
4. Press 1 at any pass: same / different number (10 digits, read back slowly, one retry). A callback that cannot be confirmed puts the caller **back in line** (no hang up). A confirmed callback becomes a **Contact Request** routed to the callback queue, the caller hears a confirmation and the call ends.

## Why the original place in line is kept (the one idea of this skill)
A callback requested after 12 minutes of waiting would normally be ordered by the time its Route Work ran (12 minutes in) and join the back of the line. Fix: **stamp the entry time first** and give it to Route Work as **`requestedDateTime`** on every callback. The queues of the voice calls and of the callbacks must share one routing configuration (see `afcc-callback-routing-design`) so the oldest request wins across both. The platform describes `requestedDateTime` as the "custom requested date time ... used for Speed to Answer reporting"; whether it also decides the order **was not verified** (test it, section Test E).

## The two flows
| Flow | Phone channel points at it? | Elements |
|---|---|---|
| **Main** (`Queued_Callback_IVR_InQueue`) | **Yes** | Start -> **Stamp Queue Entry Time** (first element) -> Get Voice Call -> Get Contact -> Check Availability for Routing -> Welcome -> Offer Callback -> Caller Choice. Press 2: **Set In-Queue Experience -> Route Work (voice queue)**. Press 1: number choice chain -> Create Contact Request -> **Route Work (callback queue, `requestedDateTime` = entry time)** -> confirmation -> End Call. |
| **In-queue** (`InQueue_Callback_Experience`) | No, it is called by the main flow | Get Voice Call -> Init Loop -> **Get Queue Status** -> Loop Offer Callback (wait time + place; the callback offer is added from the second message) -> Loop Choice -> Play Hold Music (Media) -> Increment Loop -> straight back to Get Queue Status (**no loop limit**). Press 1: the same number chain -> Create Contact Request -> **Route Work (`requestedDateTime` = the entry time that came in)** -> confirmation -> End Call. |

## HOW THE MAIN FLOW CALLS THE SECOND FLOW AND PASSES VALUES (syntax)

### The node: Set In-Queue Experience (`inQueueFlowAction`)
Action name `inQueueFlowAction`, label "Set In-Queue Experience", category Voice. Inputs (from `/services/data/v68.0/actions/standard/inQueueFlowAction`):
| Input | Meaning | What we set |
|---|---|---|
| `recordId` | the VoiceCall Id (**required**) | `{!recordId}` (the main flow's own input variable) |
| `flowLabel` | the in-queue flow to run (**required**) | the in-queue flow's **API name**, as Flow Builder saved it: `InQueue_Callback_Experience` |
| `minimumWaitTime` | optional; exact meaning not confirmed (we used 10) | `10` |
| `flowParametersJson` | optional **JSON object**: one key per **input variable** of the in-queue flow, value = text | `{"queueEntryTimeText":"{!queueEntryTimeAsText}"}` |

The exact XML (this is what Flow Builder writes; the render script produces it):
```xml
<actionCalls>
    <name>Set_In_Queue_Experience</name>
    <label>Set In-Queue Experience</label>
    <actionName>inQueueFlowAction</actionName>
    <actionType>inQueueFlowAction</actionType>
    <connector><targetReference>Route_Call_to_Queue</targetReference></connector>
    <faultConnector><isGoTo>true</isGoTo><targetReference>Route_Call_to_Queue</targetReference></faultConnector>
    <flowTransactionModel>CurrentTransaction</flowTransactionModel>
    <inputParameters><name>recordId</name><value><stringValue>{!recordId}</stringValue></value></inputParameters>
    <inputParameters><name>flowLabel</name><value><stringValue>InQueue_Callback_Experience</stringValue></value></inputParameters>
    <inputParameters><name>minimumWaitTime</name><value><stringValue>10</stringValue></value></inputParameters>
    <inputParameters><name>flowParametersJson</name><value><stringValue>{&quot;queueEntryTimeText&quot;:&quot;{!queueEntryTimeAsText}&quot;}</stringValue></value></inputParameters>
    <nameSegment>inQueueFlowAction</nameSegment>
    <offset>0</offset>
</actionCalls>
```
- It goes **before** Route Work in the main flow; the fault connector also goes to Route Work so a failure here never strands the call.
- In Flow Builder the node lists the in-queue flow's **input variables** ("Available for input") as fields; whatever you type in a field is saved into `flowParametersJson` as `"<variableName>":"<value>"`. Type the **text formula** (`{!queueEntryTimeAsText}`), never the DateTime variable.
- **The in-queue flow must exist AND BE ACTIVE** before the main flow can reference it. If the node cannot find the flow, you forgot to activate it. Activation order: in-queue flow first, then the main flow, then point the phone channel at the main flow.
- The platform passes `recordId` to the in-queue flow itself: declare `recordId` (Text, **Available for input**) in the in-queue flow; you do not fill it in.

### The in-queue flow receives the input
Declare the variable the JSON key names, **Text, Available for input** (a flow input must be a type the node can fill; we pass text):
```xml
<variables><name>queueEntryTimeText</name><dataType>String</dataType><isCollection>false</isCollection><isInput>true</isInput><isOutput>false</isOutput></variables>
<variables><name>recordId</name><dataType>String</dataType><isCollection>false</isCollection><isInput>true</isInput><isOutput>false</isOutput></variables>
```

## DATE AND TIME: DateTime -> TEXT -> DateTime (read this, it is where it went wrong)
The entry time is a **DateTime**, an input has to be **text**, so convert it deliberately on both sides.

**Main flow** - stamp first (the very first element after Start), then a text formula:
```xml
<assignments><name>Stamp_Queue_Entry_Time</name> ... assign  queueEntryTime = $Flow.CurrentDateTime ... connector -> Get_Voice_Call</assignments>
<formulas><name>queueEntryTimeAsText</name><dataType>String</dataType><expression>TEXT({!queueEntryTime})</expression></formulas>
```
**In-queue flow** - turn the text back into a DateTime, then use it everywhere (Route Work `requestedDateTime`):
```xml
<formulas><name>entryTimeValue</name><dataType>DateTime</dataType>
<expression>IF(ISBLANK({!queueEntryTimeText}), {!$Flow.CurrentDateTime}, DATETIMEVALUE(SUBSTITUTE(SUBSTITUTE({!queueEntryTimeText}, "T", " "), "Z", "")))</expression></formulas>
```
(In flow XML the double quotes are written `&quot;`.) `Init Loop` assigns `queueEntryTime = entryTimeValue`. If the text is ever empty the flow's own start time is used, so the callback is still created (only the place in line is then not the original).

**Proven in the org (a throwaway autolaunched flow run from Apex, Dec 2026, running user in America/New_York):**
| Way of making the text | Result | Converts back? |
|---|---|---|
| **`TEXT({!queueEntryTime})`** | `2026-12-01 23:05:18Z` (GMT, to the second) | **Yes**: `DATETIMEVALUE(...)` returned 23:05:18 GMT; the difference to the original was only the dropped milliseconds (-0.5 s) |
| **Merging the variable directly** `"{!queueEntryTime}"` | `12/1/2026, 6:05 PM` (the running user's **local** time, minute precision, locale format) | **No**: wrong zone, no seconds, and not a format `DATETIMEVALUE` reads |

So the field must hold the TEXT formula. This was a real mistake in our build (the node had the raw merge in two versions) and it would have broken every callback's entry time.

## TIMEOUT PATH ON EVERY PROMPT AND ON THE HOLD MUSIC (do this on every Play Prompt)
Every `playPromptAsyncAction` in both flows has its **timeout path enabled** and the **Timeout connector goes to the same node as the normal connector**. Reason: these nodes play something and wait for a response. A caller who hears a message or the hold music presses nothing, so the node ends by **timing out**, and the flow must continue. With the path disabled the node waits up to a day (the old default of `offset 1` `offsetUnit Days`) or the loop does not continue.
```xml
<offset>1</offset>
<offsetUnit>Minutes</offsetUnit>
<storeOutputAutomatically>true</storeOutputAutomatically>
<timeoutConnector><targetReference>Loop_Choice</targetReference></timeoutConnector>   <!-- same element as the normal <connector> -->
<timeoutPathUsage>EnableTimeoutPath</timeoutPathUsage>
```
- **Message and keypad prompts:** 1 minute. A keypad prompt (offer, number choice, number entry, read-back confirmation) that times out lands on the Decision that follows it, which reads an empty `dtmfInput` and takes its **default** branch (for the loop offer: hold music; for the number choice: the number the caller is on).
- **Hold music (Media):** **2 minutes**. After 2 minutes the timeout fires and the flow passes to Increment Loop, then Get Queue Status and the offer again. If the music file ends sooner, the normal connector does the same. So the 2 minutes is the hold, not a limit on the loop.
- **End Call:** 5 minutes with the timeout path to the end element (already in the base skill).
- **Keypad prompts also get the exact Input Value Length** (`inputValueLength` 1 for a single key, 10 for a phone number, next to min/max length) so the prompt completes when the last digit is pressed. In the active versions: every keypad prompt of the in-queue flow, and `Offer_Callback` and `Choose_Callback_Number` of the main flow. Not tested on a live call whether this makes the response instant.
- The main flow (`Queued_Callback_IVR_InQueue`) has the same timeout on all 9 of its prompts; the templates of both flows have it. The hold music node written by `render_flows.py` in media mode has it too, and so does the placeholder node.

## Prerequisites
Same as `afcc-queued-callback-ivr` (Native Voice working, a voice queue, a Contact Request service channel + callback queue sharing the voice queue's routing configuration, members in both queues, presence status with both channels, API 68 project, always `-o <alias>`, `sf` from PowerShell on Windows). Plus:
- The restricted picklist `ContactRequest.Callback_Type__c` with the value **`Queued Callback`** (asset: `afcc-scheduled-callback-scheduler/assets/.../Callback_Type__c.field-meta.xml`). Values in our org: `Queued Callback`, `Scheduled Callback` only. Set `stamp_callback_type` false if you do not have it.
- A **hold music media** uploaded in Setup (Voice media; our label: `Hold Music`). The Media Label in the Play Prompt picker is what you reference.

## Steps
1. **Inspect (read only)** as in `afcc-queued-callback-ivr` step 1: phone service channel Id, voice queue Id, callback queue Id, the ContactRequest service channel dev name.
2. **Write `cfg.json`** (keys at the top of `scripts/render_flows.py`).
3. **Render and deploy as Draft:**
```
py -3 scripts/render_flows.py --config cfg.json --out-dir force-app/main/default/flows
sf project deploy start -o <alias> -m "Flow:InQueue_Callback_Experience" -m "Flow:Queued_Callback_IVR_InQueue" --dry-run
sf project deploy start -o <alias> -m "Flow:InQueue_Callback_Experience" -m "Flow:Queued_Callback_IVR_InQueue"
```
   Default `hold_music_mode` is `placeholder`: a spoken placeholder in the hold music node and **both flows stay Draft**, because in our org the CLI could not deploy a Media prompt (next step).
4. If you want to try the Media node straight from the CLI set `"hold_music_mode": "media"` (and `"hold_music_media"`, `"hold_music_minutes"`, `"status"`). If you get **"Enter a valid media label and try again"** (or a platform error mentioning `VoiceEngagementMediaUsage`), that is the platform check, not your label: use placeholder mode.
5. **Set the hold music in Flow Builder** (open the in-queue flow, node *Play Hold Music*): Prompt Type **Media**, Media Label **your hold music**, Language and Voice Profile **empty** (Flow Builder clears them for Media), the node's own time = **2 minutes** (`offset 2`, `offsetUnit Minutes`) **with the timeout path ENABLED**: tick "Enable timeout path" on the node and connect its **Timeout** connector to **Increment Loop** (the same element the normal connector goes to). Without it the loop does not continue after 2 minutes, so this is what makes the hold music a timed pause: after 2 minutes the flow passes to the next node and offers the callback again; if the music file ends sooner the normal connector does the same. Save as a new version. `hold_music_node.xml.part` is the exact XML of the finished node.
6. **Activate in this order:** `InQueue_Callback_Experience`, then `Queued_Callback_IVR_InQueue` (open the Set In-Queue Experience node and check that the field shows `{!queueEntryTimeAsText}`), then point the phone channel at the main flow (Setup > Communication Channels > the voice channel > Omni-Flow, or `sessionHandlerType Flow` + `sessionHandlerFlow` by metadata; keep a backup of the channel file).
7. Test (below).

## Test (a human must place the calls; all of this was NOT run on a live call)
- **A** Press 2 and wait: the call is in the voice queue; the in-queue flow starts; you hear the wait/position offer, then the music for ~2 minutes, then the offer again.
- **B** Press 1 during a pass, same number: a Contact Request exists with `Callback_Type__c = Queued Callback`, `IsCallback`, the caller's phone, in the callback queue; the call ends; the voice call leaves the queue.
- **C** Press 1, different number, confirm; and the failure case (wrong twice) returns you to the line with a message.
- **D** Press 1 at the very start (main flow): the Contact Request also carries the entry time.
- **E (the point of the skill)** Wait several minutes, press 1, then compare in `PendingServiceRouting` the callback's position against calls that entered after you did. `SELECT WorkItemId, RoutingPriority, SecondaryRoutingPriority, TargetAcceptDateTime, CreatedDate FROM PendingServiceRouting` and check the order the utility pushes them. If `requestedDateTime` does not give the original place, tell the customer.
Check the Contact Request's requested time too (the flow `Route_Callback` passes `queueEntryTime`).

## Things we got wrong and how they were fixed (so you do not repeat them)
| Problem | Cause | Fix |
|---|---|---|
| Callbacks asked mid-wait would lose their place | Route Work uses the time it ran | Stamp the entry time first and pass it as `requestedDateTime` |
| Entry time unreadable in the in-queue flow | Main flow merged the DateTime directly into the JSON text (`12/1/2026, 6:05 PM`, local time, no seconds) | A text formula `TEXT({!queueEntryTime})` for the field; convert back with `DATETIMEVALUE(SUBSTITUTE(SUBSTITUTE(...)))` |
| Main flow could not reference the in-queue flow | The in-queue flow was not activated | Activate it first; then the main flow |
| Hold music node: "Enter a valid media label" on every deploy, whatever name | The platform's own media check failed in the CLI deploy (error mentions `VoiceEngagementMediaUsage.IsDefault`); the same flow saved from Flow Builder is fine | Deploy a placeholder as Draft and set the Media node in Flow Builder |
| The caller heard "press 1" twice, back to back | The main flow offers the callback (press 1 / press 2), and when the caller pressed 2 or nothing the in-queue flow's first message offered it again at once (`loopOfferText` itself says "press 1" only once). A second possible source: the main `Offer_Callback` prompt retries up to 2 times when nothing is pressed (`requireResponseRetry` true), which replays the offer | **Applied in the active version 8:** Init Loop still goes to Get Queue Status (the first message reads the wait time and place), and `loopOfferText` adds the offer only when `loopCount` is not 0: `... & {!placeTextLoop} & IF({!loopCount} = 0, "Please stay on the line.", "To receive a callback and keep your place in line, press 1. <break time=\"0.7s\"/> Otherwise, please stay on the line.")`. The retry on the main `Offer_Callback` was not changed (turn it off if callers still hear the main offer repeated: no key already means "stay in line"). Not tested on a live call |
| The loop offer did not read the estimated wait time | `waitTextLoop` said nothing when `estimatedWaitTime` was 0 (or blank), and a fresh queue often reports 0 | Blank still says nothing (the status call failed), but 0 or under a minute now says "The estimated wait time is less than a minute." The wait time and the place in line are part of every `loopOfferText` |
| Prompts waited (up to a day) or the flow stopped when the caller pressed nothing | The Play Prompt nodes had the timeout path disabled (`offset 1 Days`, `DisableTimeoutPath`) | **Every** Play Prompt: `offset 1 Minutes`, `EnableTimeoutPath`, Timeout connector to the same next node; hold music 2 minutes. Applied to both flows and to the templates |
| After 2 minutes the hold music did not pass to the next node | The Media node had the timeout path disabled (offset alone does nothing) | Enable the timeout path on the node and connect the Timeout connector to Increment Loop. The template and `hold_music_node.xml.part` have it |
| Media node written by hand failed | Language and Voice Profile must be empty for a Media prompt | Copy the node Flow Builder saves (`hold_music_node.xml.part`) |
| A caller who fails the number check would be hung up while holding their place | Copied the start-of-call goodbye | In the in-queue flow a failed confirmation says "you are still in line" and returns to the loop |
| Pressing 1 on the loop offer could wait for the prompt to time out | The prompt only had min/max length | In the active version the builder also set **Input Value Length = 1** on the loop offer prompt (`inputValueLength` 1, with `maxInputValueLength` 1 and `minInputValueLength` 1), so one key press completes it. The template has it. Not tested on a live call whether it makes the response instant |
| The loop stopped offering after 10 passes (our first build had a "Loop Limit" decision that ended the in-queue flow) | A limit was added to be safe, but a caller can legitimately wait much longer | **Do not limit the loop.** The Loop Limit decision is gone from the template: Increment Loop goes straight back to Get Queue Status. In the test org the active version had both branches of the limit pointing back to Get Queue Status. Delete a leftover Loop Limit decision in Flow Builder (the CLI cannot redeploy a flow that has the Media node) |
| "In queue" Callback Type | The picklist is restricted to `Queued Callback` and `Scheduled Callback` | Use `Queued Callback` for every in-queue callback |
| A test flow could not be deleted | An **active** flow cannot be deleted by metadata; deploying status Obsolete only adds a Draft version | Deactivate and delete in Setup (Flows) |
| Quote and encoding quirks while building | Windows PowerShell 5.1 `Set-Content` writes a BOM into JSON; `<=` must be `&lt;=` in flow XML formulas | Write files without a BOM; escape `<` in formulas |

## Gotchas (from `afcc-queued-callback-ivr`, still true)
Play Prompt with key input needs `responseValues` not empty and min/max length; hand-made voice actions must match what Flow Builder writes; never play a prompt or End Call after the caller hung up (the transaction rolls back); `<ends>` needs API 68; group top-level elements; SSML supports only `<break>` and `<phoneme>`; keyed numbers are US 10 digits. See that skill for details.

## Reading the queue status (`getQueueStatusAction`, label "Get In-Queue Status")
Input `recordId` (the VoiceCall). Outputs: `queuePosition` (integer, **1 = agents pick it up next**) and `estimatedWaitTime` (integer, **seconds**). Both are calculated when the action runs, so the loop calls it before every offer. Use the fault connector to continue with the offer if the call fails.

## Verified vs not verified (Dec 2026)
**Verified:** both flows deploy (Draft) and activate; the templates render back to the two flows that were deployed and activated in the org (in-queue version 8 and main version 8 in the test org; identical except two description sentences that were made generic); the DateTime -> text -> DateTime conversion (test flow); the action input/output names (`inQueueFlowAction`, `getQueueStatusAction`, `routeWork.requestedDateTime`); the Media node as Flow Builder saved it.
**Not verified on a live call:** how a very long endless loop behaves (the platform's maximum duration of one flow interview while the call holds is unknown: test a long hold); that Set In-Queue Experience runs the in-queue flow with the JSON input arriving as `queueEntryTimeText`; the meaning of `minimumWaitTime`; whether the platform also re-runs the in-queue flow by itself (our loop is inside the flow; the hold music's 2 minutes is the node's own wait, ended by its timeout path); the spoken wait/position text; that `requestedDateTime` keeps the original place in line; that the voice call leaves the queue when the callback is accepted and the call ends; the SSML pacing; non-US numbers.
