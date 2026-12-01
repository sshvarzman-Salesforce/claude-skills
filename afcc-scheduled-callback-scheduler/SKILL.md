---
name: afcc-scheduled-callback-scheduler
version: 1.0
description: Build a Calendly-style "Callback Scheduler" tab for the Service Console on Salesforce Voice / Omni-Channel. Reps pick a 30-minute slot (next 7 business days, 9-5 US Eastern, slots show an interval like 1:00 PM - 1:30 PM and how many callbacks are left, full or past slots are grayed out), optionally pick a Contact and/or type a phone number, and an autolaunched flow creates a Contact Request (Callback Type = Scheduled Callback) and uses Route Work "Schedule work item routing" to push it into a Scheduled Callbacks queue when the slot starts. Includes the slot object, Apex controller, booking flow, LWC, tab, permission set and the routing-priority choices. Use when asked for scheduled callbacks, callback time slots, a booking screen for callbacks, Route Work scheduled routing, or limiting callbacks per slot.
---

# Scheduled callback scheduler (slots + booking flow + Service Console tab)

Tested in an SDO org (BWAMIDOOctober2026, Dec 2026). Scenario served: an agent (or later a chat/AI agent) books a callback for a set date and time; at the start of that 30-minute window the callback is pushed to the queue and waits for the next free rep, who dials the customer. The customer is given a window, not an exact time.

## What gets built
| Piece | Name | Notes |
|---|---|---|
| Custom object | `Callback_Slot__c` | `Start_Time__c` (DateTime, required), `Capacity__c` (default 5), `Booked__c` (default 0), `Remaining__c` (formula `MAX(Capacity-Booked,0)`). POC data; in production admins maintain these rows (and capacity per slot could come from WFM). |
| Picklist field | `ContactRequest.Callback_Type__c` | `Queued Callback` / `Scheduled Callback`. **Exists in the SDO orgs; create it elsewhere** (asset provided). |
| Apex | `CallbackSchedulerController` (+Test) | `getSlots()`, `resetSlots()`, `book(slotId, contactId, phone)`, `contactInfo(contactId)` |
| Flow | `Schedule_Callback` (AutoLaunchedFlow) | Books one callback (below) |
| LWC | `callbackScheduler` | The Calendly-style screen |
| FlexiPage + Tab | `Callback_Scheduler` | AppPage with the LWC; tab icon `Custom9: Calendar` |
| Permission set | `Callback_Scheduler_Access` | object, class, flow, tab, `Callback_Type__c` |
| Queue + routing config | `Scheduled Callbacks` | created by the admin; see "Routing priority choice" |

## The screen
Left: title, facts (30-minute slots, Eastern Time 9-5, next 7 business days), legend, **Reset all slots** button (confirm dialog; recreates every slot with 5 callbacks free; already booked Contact Requests are NOT touched). Middle: 7 day chips (weekday, date, "N open" / "Full") and the time grid for the selected day; each slot shows `1:00 PM - 1:30 PM` and `5 left`; a slot with 0 left or already started is grayed and disabled. Right: after a slot is picked - "Estimated callback time" + interval + day, a **Contact** record picker (optional, can be left blank), a **phone** field (optional) with a live note saying which number will be used, an error/success message and **Schedule callback**.
**Phone rule (screen and flow agree): a typed number always wins; otherwise the contact's Phone (then MobilePhone); with neither the booking is refused.**
After a booking the grid refreshes (that slot goes down by 1; at 0 it grays out).

## The booking flow `Schedule_Callback`
Inputs `slotId`, `contactId` (optional), `phoneInput` (optional). Outputs `ok`, `message`, `contactRequestId`.
1. **Get Slot**; **Slot Open?** (exists, `Booked < Capacity`, start in the future) else message "That time slot is full or has already started."
2. **Has Contact?** -> **Get Contact** (Phone, MobilePhone).
3. Formulas: `phoneRaw` (typed, else contact Phone, else Mobile) -> `phoneDigits` (strip space ( ) - . +) -> `phoneE164` (10 digits -> +1..., or 11 starting with 1 -> +...; else blank). **Phone Valid?** else "Enter a callback phone number (10 digits), or choose a contact that has a phone number." (US numbers only.)
4. **Create ContactRequest**: `IsCallback` true, **`Callback_Type__c` = Scheduled Callback**, `PreferredPhone` = `phoneE164`, `PreferredChannel` Phone, `WhoId` = the contact (may be blank), `IsPreviewCallback`, `AvailableCallbackAttempts`, `DelayBetweenCallbackAttempts`, a description with the slot name. Stores the Id in `contactRequestId`.
5. **Route Work** (`routeWork` action): record = the Contact Request, service channel = the Contact Request channel, queue = Scheduled Callbacks, `routingType QueueBased`, **`routingStartOption = ScheduledDateTime`**, **`scheduledDateTime` = the slot's Start_Time__c** (this is the "Schedule work item routing -> Schedule a date and time" option in Flow Builder). Result: a `PendingServiceRouting` row with `ScheduledRoutingDateTime` = the slot start; the request waits in the queue until then.
6. **Update Slot**: `Booked__c + 1`. 7. Message "Callback scheduled for Wed Dec 2, 9:00 AM - 9:30 AM ET on +1344...".
Fault paths return clear messages. Overbooking is guarded by the flow (re-reads the slot) but not locked: two reps clicking at the same instant on the last seat could both succeed. Fine for a POC; for production add a record lock or a unique-slot rule.

## Routing priority choice (the key design decision - explain it to the customer)
Waiting work is ordered by routing priority (lower number = better), then secondary priority, then TargetAcceptDateTime, then request time; the **queue itself does not matter** (see skill `afcc-callback-routing-design`).
- **Option A - scheduled callbacks go first:** give the Scheduled Callbacks queue its **own routing configuration with a lower number** than voice and queued callbacks (example built: scheduled = 2, voice and queued callbacks = 3). When a slot starts, the callback is offered ahead of waiting calls. It still never interrupts a rep who is on a call (capacity 100%): it goes to the next rep who frees up.
- **Option B - scheduled callbacks join the line like everyone else:** point the Scheduled Callbacks queue at the **same routing configuration** as the voice queue and the in-queue callbacks. At the slot time it joins the line behind work already waiting (oldest request first). **Caveat (unverified):** "request time" may mean when Route Work ran (the booking, possibly days earlier), which would put the callback ahead of everything. The fix to try: set Route Work's `requestedDateTime` input to the slot start (one more input on the Route Work element) and test the push order.
The routing configuration and queue are Setup records you create; this skill only references the queue by Id.

## Prerequisites
- Skill `afcc-queued-callback-ivr` prerequisites (Native Voice, Enhanced Omni-Channel, a **service channel whose entity is ContactRequest**, presence status covering the Phone and the Contact Request channels). `sf` CLI, Python 3, API 68 (`sourceApiVersion 68.0`).
- A **Scheduled Callbacks queue** (supports ContactRequest, routing configuration with 100% capacity, members) - see step 2.
- A Lightning **console** app to put the tab in. Always pass `-o <alias>`.

## Steps
1. **Inspect**: same queries as `afcc-queued-callback-ivr` step 1 (channels, queues, routing configurations). Confirm `ContactRequest.Callback_Type__c` exists: `sf sobject describe -s ContactRequest -o <alias>`.
2. **Queue + routing configuration** (user decision, see above). Create the queue with `queueSobject ContactRequest`, members, and the routing configuration for option A or B. The asset `queue.queue-meta.xml.template` of skill `afcc-queued-callback-ivr` works. Get the 18-char Id: `SELECT Id FROM Group WHERE Type='Queue' AND Name='Scheduled Callbacks'`.
3. **Copy the assets** into the sfdx project: everything under `assets/force-app/main/default/` except `flows/*.template`. If `Callback_Type__c` already exists in the org, skip `objects/ContactRequest/`.
4. **Render the flow**: write `cfg.json` (header of `scripts/render_flow.py`) and run
   `py -3 scripts/render_flow.py --config cfg.json --out force-app/main/default/flows/Schedule_Callback.flow-meta.xml`
5. **Deploy and test Apex**: `sf project deploy start -o <alias> -d force-app --test-level RunSpecifiedTests --tests CallbackSchedulerControllerTest --wait 15` (dry-run first with `--dry-run`). `sourceApiVersion` must be 68.0.
6. **Permissions**: assign `Callback_Scheduler_Access` to every user of the tab (`PermissionSetAssignment`). Required fields (`Start_Time__c`, `Capacity__c`, `Booked__c`) must NOT be listed in the permission set's `fieldPermissions` (deploy error "You cannot deploy to a required field").
7. **Tab in the console app**: `sf project retrieve start -o <alias> -m CustomApplication:<AppDevName>`, run `py -3 scripts/add_tab_to_app.py <app file>` (adds the `<tabs>` entry and the console workspace mapping), deploy only that app file. App developer names in an SDO: `SDO_Service_Console` ("Service - Console"), `Service_BMO`.
8. **Create the slots**: open the tab and click **Reset all slots**, or run `sf apex run -o <alias> -f scripts/book_test.apex` (it resets, books and prints). Users must reload (Ctrl+F5): open tabs keep the old component.
9. **Test** with `scripts/book_test.apex` (expect: three bookings in one slot -> booked 3, remaining 2; the typed number beats the contact's; no phone is refused; each Contact Request has type Scheduled Callback; each has a PendingServiceRouting row with `ScheduledRoutingDateTime` = slot start and the Scheduled Callbacks queue). **Clean up**: `sf data delete record -o <alias> -s ContactRequest -i <Id>` for each (also removes its routing row; **Apex cannot delete queue-based PendingServiceRouting**), then Reset all slots. Finally click through the screen once as a real user.

## Configuration knobs (all in `CallbackSchedulerController`)
`TZ` (`America/New_York`), `FIRST_HOUR` 9, `LAST_HOUR` 17 (the last slot starts 16:30), `BUSINESS_DAYS` 7, `CAPACITY` 5, slot length (30 minutes: the loop over `{0, 30}` and `addMinutes(30)`). Callback attempts, delay and preview/auto-dial are in the flow (`render_flow.py` config). `IsPreviewCallback=false` = automatic dial when the rep accepts. A different phone country: change the `phoneE164` formula.

## Gotchas
- **Route Work's scheduling option value is `ScheduledDateTime`.** It is not documented anywhere handy and the action never validates the value (the REST action `POST /services/data/v68.0/actions/standard/routeWork` returns success for any string, then routes **immediately**). Prove scheduling by checking `PendingServiceRouting.ScheduledRoutingDateTime` after a test; describe the action with `GET /services/data/v68.0/actions/standard/routeWork`.
- `Invocable.Action.createStandardAction('routeWork')` in Apex is NOT valid ("isn't a valid action type"): routing is done from the flow, which Apex starts with `Flow.Interview.createInterview`.
- **Apex names are case-insensitive**: a local variable `tz` shadowed the constant `TZ` and broke `Datetime.format(String, TZ)`. Name locals differently (`etZone`).
- Build slot times as `Datetime.newInstanceGmt(date, time)` minus `TimeZone.getOffset(...)`; never `Datetime.newInstance(date, time)` (it uses the running user's time zone).
- `Datetime.format(pattern, 'America/New_York')` is used for every label so the screen is Eastern whatever the user's own time zone is.
- Tab icon: the **number** in the motif decides the icon, not the label text (`Custom20: Calendar` showed a plane; `Custom9: Calendar` is the calendar).
- A deleted or recreated queue breaks the flow (it stores the queue Id): re-render and redeploy.
- A queue with no members silently holds the callbacks.

## Verified vs not verified (Dec 2026)
Verified: Apex tests; booking through the flow (Apex-driven test) for contact-phone, typed-phone and no-contact; refusal without a phone; slot counts; the scheduled routing row (ScheduledRoutingDateTime = slot start, in the Scheduled Callbacks queue); the screen renders and books (screenshot confirmed grayed past slots, counts, success message); templates render back to the deployed flow.
**Not verified:** a scheduled callback actually reaching a rep when the time arrives and the dial; the push order against waiting calls (priority options A/B, and the `requestedDateTime` idea); two simultaneous bookings of the last seat; non-US phone numbers.

## Not built (discussed, with how)
- Callback back to the **same rep**: the customer only asked whether it is possible. Per-agent queues work (stamp the Contact Request with the agent, look up that agent's queue, Route Work to it; priorities still apply; an offline agent means the callback waits unless you add a fallback). See `afcc-callback-routing-design`.
- After-hours **chat** booking with "next open day if today is full", **WFM**-driven capacity and call-volume forecasts, an **AI agent** that books, **reporting** (scheduled vs dialed, source channel): `afcc-callback-routing-design` lists the approach for each.
