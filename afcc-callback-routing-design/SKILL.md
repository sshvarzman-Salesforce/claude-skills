---
name: afcc-callback-routing-design
version: 1.1
description: Design guide for callbacks on Salesforce Voice / Omni-Channel - how queues, routing configurations and routing priorities decide who gets what first, how to make in-queue callbacks hold the caller's place in line, how to make scheduled callbacks go first or join the line, the exact ordering rules and their caveats, a map of typical customer callback scenarios (in-queue, after-hours chat, agent-scheduled, AI-agent-scheduled) to what is built and what is not, and how to build the missing pieces (WFM-driven slots, chat booking, same-rep callbacks with queue-per-agent, auto-dial, reporting, an Apex action that returns an agent's capacity percentage). Use when designing or explaining callback routing, choosing routing priorities, answering "does the callback keep its place in line", "can scheduled callbacks take precedence over calls", "can the callback go back to the same agent", or scoping a callback project against customer requirements.
---

# Callback routing design (priorities, queues, scenarios)

Companion to `afcc-queued-callback-ivr` (callback offered at the start of the call), `afcc-inqueue-callback-experience` (callback offered at any moment of the wait, with hold music, keeping the original place) and `afcc-scheduled-callback-scheduler` (time-slot booking). Read this first when you must explain or choose the routing behavior.

## 1. How Omni-Channel decides what a free rep gets (queue-based routing)
Source: Salesforce Slack #technical-omnichannel-routing (Craig Paterson, Sasha Golubova) plus general Omni knowledge. "Unverified" = not confirmed in a source; test it.
1. When a rep frees up, Omni looks at the waiting work across **all queues the rep belongs to** and pushes the highest-priority item. **The queue the item sits in does not matter.** Only the priority fields on the `PendingServiceRouting` (PSR) record count.
2. Sort order: **(1) routing priority** (comes from the queue's routing configuration; **lower number = higher priority**; general Omni knowledge), **(2) secondary routing priority**, **(3) TargetAcceptDateTime** (earliest first), **(4) requested/created time** (oldest first).
3. Two queues, same routing priority, secondary priority and TargetAcceptDateTime blank -> the **oldest request is pushed first, interleaved across both queues as if one list**. ("Oldest" most likely = when the routing request was created, i.e. when Route Work ran - **unverified**.)
4. Exceptions: the rep needs **capacity on the item's channel**; if full on one channel the next item for another channel is pushed and the skipped items keep their place; other reps in the same queues may take items first.
5. A queue should hold **one object type** (Case and Chat in one queue can cause priority problems). So voice calls, Contact Requests (callbacks), cases and chats each need their own queues - and their own service channel.
6. Secondary routing priority: if the main priority ties, an item **with** a secondary priority always beats one without, even against the other queue. How secondary values compare to each other: unverified. Secondary never overrides a better main priority.
7. TargetAcceptDateTime is a **deadline target, not a "don't send before" time**: a future date does not delay delivery, it only affects sort; past dates sort ahead of future dates (confirmed); how empty compares to past is unverified; changing it on an already pending queue-based item may not re-sort it - set it at routing time (Route Work, in Flow).
8. Make one queue go first or last: **different main routing priority numbers** (lower = first). Sharing the number = one shared line.

## 2. The two designs we built (and why)
| Item | Queue | Service channel | Routing configuration |
|---|---|---|---|
| Inbound voice calls | voice queue (e.g. General Voice) | Phone (`sfdc_phone`, VoiceCall) | voice config: priority N, 100% capacity, Least Active |
| **In-queue callbacks** | callback queue (Contact Request) | callback channel (ContactRequest) | **the SAME routing configuration as the voice queue** |
| **Scheduled callbacks** | Scheduled Callbacks queue (Contact Request) | the same callback channel | Option A: its own config with a **lower number** (example: 2 vs 3) -> goes first when due. Option B: the **same config** as voice -> joins the line |

- **In-queue callback holds the place in line:** same routing config (same priority, nothing secondary) in two queues = one list ordered by arrival. The callback is offered at the **start** of the call so its arrival time is about the same as the call's. (If you offer it later in the call, the place is not held **by default**.)
- **Callback offered mid-wait, still holding the original place (skill `afcc-inqueue-callback-experience`):** stamp the time the caller entered the main flow (first element), hand it to the in-queue flow (Set In-Queue Experience, `flowParametersJson`, as **TEXT**), and give it to Route Work as **`requestedDateTime`** on the callback's routing. The same lever fixes Option B of scheduled callbacks (`requestedDateTime` = slot start). The platform labels `requestedDateTime` "used for Speed to Answer reporting"; that it also decides the push order is **unverified**: test it (section 5).
- **Scheduled callbacks - Option A (precedence):** lower priority number = better. When the slot starts the callback is offered before waiting calls and queued callbacks. It never interrupts a rep on a call (capacity 100%).
- **Scheduled callbacks - Option B (same line):** shares the voice routing config, so at the slot time it takes its turn by request time. **Caveat:** if "request time" is the booking time (days earlier) it would jump the line. Fix to try: set Route Work `requestedDateTime` = slot start in the `Schedule_Callback` flow, then test the push order (section 5).
- Callback routing configurations: Percentage of capacity **100**, routing model Most Available or Least Active (External Routing is incompatible with Native Voice). The rep's presence status must include **both** channels (e.g. "Phone & Callbacks - Available").
- A **queue with no members** silently holds the work: always add members.

## 3. Customer scenarios -> status
| Scenario (typical wording) | Status | How |
|---|---|---|
| 1 In-queue callback: caller waiting, wait is long, asks for a callback the same day and keeps their place | **Built** (`afcc-queued-callback-ivr` at the start of the call; `afcc-inqueue-callback-experience` at any moment of the wait) | IVR offers it at the start; shared routing config; mid-wait offers carry the entry time as `requestedDateTime`. A "only when the wait is long" gate is a Decision on `estimatedWaitTime` / `queueSize` (`getQueueStatusAction` documents seconds). |
| 2 After-hours callback from chat: customer picks a slot, slots limited per day, if today is full offer the next open day | **Not built** | Reuse `Callback_Slot__c` + the `Schedule_Callback` flow. Add: a chat (Messaging/ECv2) flow or Agentforce action that (a) checks Business Hours, (b) reads open slots (first day with `Remaining__c > 0` after now = "next open day"), (c) shows them (a card / quick replies), (d) calls `Schedule_Callback`. The customer has no Contact picked: pass the contact of the messaging session and the phone typed in chat. |
| 3 Human-agent-scheduled callback with WFM-aware 30-minute slots by queue | **Partly built** | The scheduler tab is the booking screen. Missing: slots sized from WFM (below), a per-queue slot set, launching it from the live call/case (pass the VoiceCall as `WhatId`, the rep as the scheduling agent), returning to the same rep. |
| 4 AI-agent-scheduled callbacks (handles scenario 3 too) | **Not built** | Expose `Schedule_Callback` as an agent action (flow action with Input slotId/contactId/phone) plus a "get open slots" action (an Apex invocable over `Callback_Slot__c`). External WFM calls would use an Apex callout / External Service. |
| "Callback waits for the next free agent, then dials the customer" | **Built** (queue + routing) | Auto-dial: set `IsPreviewCallback = false` on the Contact Request (flows have the `preview` setting). |
| Customer gets a window (10:00-10:30), not an exact time | **Partly** | The screen shows the interval; nothing yet tells the customer (add it to the confirmation prompt / SMS / email). |
| Reporting: scheduled vs dialed, and which channel each came from | **Not built** | See section 4. |
| Callback back to the agent who scheduled it | **Not built** (asked as "is it possible?" - yes) | Section 4. |

## 4. How to build what is not built
- **WFM-driven capacity**: either (a) a scheduled job/Flow that creates `Callback_Slot__c` rows from the WFM export (capacity = agents scheduled x callbacks per agent, lower in busy hours, higher when the forecast volume is low), or (b) an external callout at booking time. Keep `Capacity__c`/`Booked__c` as the contract. For per-queue slots add a `Queue__c` text/lookup on the slot and filter in `getSlots()`. Needs design with the WFM team (what is exposed, refresh rate).
- **Next open day when today is full**: in the chat flow/action, sort slots by `Start_Time__c` where `Remaining__c > 0` and `Start_Time__c > NOW`; offer the first day that has one.
- **Same rep via queue per agent** (asked as a possibility; the customer's own general rule is "next free agent"): stamp the Contact Request with the scheduling agent (`Scheduled_By__c` lookup to User, or the standard OwnerId), keep an **agent -> queue** mapping (custom metadata is cleanest), and Route Work to that agent's queue so routing priority still applies. One queue per agent = one queue + routing configuration membership per agent: script it for more than a handful of agents. An agent who is offline when the slot starts leaves the callback waiting: add a fallback (a backup member such as the team lead in each agent queue, or a time-based re-route to the shared queue). Alternative: Route Work with `agentId` (direct to one rep) - confirm it still honors priority before choosing it.
- **Auto-dial on accept**: `IsPreviewCallback = false`. The rep still has to accept the request; then Omni-Channel dials.
- **Reporting** (must-have in the requirement): `Callback_Type__c` (Queued/Scheduled) is already stamped by the scheduler; the queued IVR flow stamps it when `stamp_callback_type` is true. Add `Source_Channel__c` (IVR, Chat, Rep, AI Agent) to ContactRequest and set it in each creating flow. "Dialed" = an outbound `VoiceCall` whose `RelatedRecordId` is the Contact Request (Salesforce sets it on the callback call). Build a custom report type ContactRequest -> VoiceCall and a dashboard (scheduled vs dialed, by type and source, abandonment).
- **Tell the customer their window**: add the interval text to the confirmation prompt (IVR), the chat message, or an SMS/email.

## 5. Test the ordering (do this before promising "holds the place")
1. Set up the real design (same routing configuration). Put yourself in a presence status covering both channels with capacity for one item.
2. Create several items in both queues (calls, callbacks; for scheduled ones use a slot a few minutes ahead).
3. Query and compare: `SELECT WorkItemId, QueueId, RoutingPriority, SecondaryRoutingPriority, TargetAcceptDateTime, ScheduledRoutingDateTime, CreatedDate FROM PendingServiceRouting ORDER BY CreatedDate` and watch the order in which the Omni-Channel utility pushes them.
4. For Option B check whether a scheduled callback booked days ago is pushed before calls that were waiting (if yes, set `requestedDateTime`).

## 6. Bonus asset: agent capacity % (Apex action for Flow)
`assets/AgentCapacityAction.cls` (+test): invocable "Get Agent Capacity Used" (category Omni-Channel). Input: agent name (or user Id). Output: `percentUsed`, `percentAvailable`, `capacityTotal`, `capacityUsed`, `openItems`, `isOnline`, `found`, `message`. Total capacity = the agent's current presence `ConfiguredCapacity` (online) else their Presence Configuration `Capacity`. Used = open `AgentWork` (Assigned/Opened): `CapacityWeight` if set (status-based items: chat 5, case 3...), else `CapacityPercentage` of the total (voice = 100), else 1 unit. Never throws (`found=false` + `message`). Verified through Apex on a demo agent with no open work (0% used); **not compared against the Service Reps dashboard of the Omni-Channel Command Center** and the non-zero case is unverified. Deploy: `sf project deploy start -o <alias> -d <folder> --test-level RunSpecifiedTests --tests AgentCapacityActionTest`.

## 7. Questions customers ask (answers from the build)
- *Contact Requests + Omni-Channel instead of Salesforce Scheduler for scenarios 2 and 3?* Yes, it works (this build); it becomes a design/process project: slots, capacity, next-day logic and WFM are yours to build, Scheduler is not required.
- *Limit slots per day from WFM capacity and offer the next open day?* Doable with the slot object, driven by WFM data (section 4); not built.
- *Callback to the agent who scheduled it?* Yes with a flow (section 4).
- *Auto-dial when the agent accepts?* Yes, `IsPreviewCallback = false`.

## 8. Platform facts learned
- Route Work (`routeWork`) is a standard invocable action usable in any flow type (autolaunched included), not only voice flows. Inputs include `scheduledDateTime`, `routingStartOption` (**`ScheduledDateTime`** to schedule), `requestedDateTime`, `acceptBy`, `agentId`, `isAgentRequired`, `queueId`, `recordsToRouteType`.
- **Set In-Queue Experience** (`inQueueFlowAction`, inputs `recordId`, `flowLabel` = the in-queue flow's API name, `minimumWaitTime`, `flowParametersJson`) runs a second Omni-Channel flow while the call waits; the second flow must be **active**. **Get In-Queue Status** (`getQueueStatusAction`, input `recordId`, outputs `queuePosition` 1 = next, `estimatedWaitTime` seconds) reads position and wait for a call that is already queued. Syntax and passing values: `afcc-inqueue-callback-experience`.
- A DateTime handed to another flow as an input must be converted to text on purpose: `TEXT({!dt})` gives `2026-12-01 23:05:18Z` (GMT, seconds; back with `DATETIMEVALUE(SUBSTITUTE(SUBSTITUTE(t,"T"," "),"Z",""))`), while merging the variable directly into a string gives the local minute-only text `12/1/2026, 6:05 PM` (tested).
- `ContactRequest.Callback_Type__c` (our field) is a restricted picklist: `Queued Callback`, `Scheduled Callback`.
- An **active** flow cannot be deleted by metadata (deploying status Obsolete only adds a Draft version): deactivate and delete in Setup.
- Salesforce Voice SSML: only `<break>` (max 3 s) and `<phoneme>`; no speed control.
- Contact Request fields: `IsCallback`, `PreferredPhone`, `PreferredChannel`, `AvailableCallbackAttempts` (max 5), `DelayBetweenCallbackAttempts` (max 10,080 minutes), `IsPreviewCallback`, `WhoId`, `WhatId`.
- Queue-based `PendingServiceRouting` rows cannot be deleted from Apex; use the REST/CLI delete (`sf data delete record`) or delete the work item.
