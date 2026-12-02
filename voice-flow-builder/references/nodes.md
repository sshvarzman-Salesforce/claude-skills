# Node reference (5 types; counts in v9: play_prompt 13, get_caller_intent 7, crm_action 7, terminal 6, collect_single_slot 1)

Common to all: `apiName` (unique id used by transitions), `type`, `name` (display), `nodeTimeoutSec` (20 for play/crm/terminal, 30 for intent/slot nodes, 59 on a final confirm), optional `description` (free text, 16 nodes use it as design note; **on terminals it carries the exit JSON**), `transitions`.
`prompt` = `{"type":"message","text":"..."}` (the only prompt type seen). Text may contain `{resource.var}`.

## 1. play_prompt — speak, then continue
```json
{"apiName":"Welcome_Message","type":"play_prompt","name":"Welcome Message","isStartNode":true,"nodeTimeoutSec":20,
 "prompt":{"type":"message","text":"Thanks for calling..."},
 "transitions":[{"type":"system_event","event":"success","target":"starting"}]}
```
Uses: greeting (start node), transfer announcement before a terminal, announcing action results (`availability__announce` reads `{resource.availabilityMessage}`), interstitials. Prompt `null` on 13 nodes in v9 = crm_action/terminal (not play_prompt). Do NOT use play_prompt as a stand-in for an action — v9 still has 4 PLACEHOLDER play_prompts (`create_new_booking`, `get_new_booking`, `update_booking_record`, `get_booking_record`) that only talk; the real work is in the adjacent crm_action.

## 2. get_caller_intent — menu OR multi-slot capture
Common props: `responseTimeoutMs` (8000; 10000 for free text), `pauseTimeoutMs` (end-of-speech silence: 3500 menus w/ long prompts, 2000 snappy), `dtmfEnabled`, `speechEnabled`, `voiceConfidence` (50), `allowInterruptions` (barge-in; false for menus whose prompt must be heard, true for quick menus/slot collection), `prompt`, `retryResponse`, `transitions`.

### 2a. Menu (intents)
```json
"intents":[{"name":"book_flight","dtmfKey":"1","phrases":["book a flight","new booking"]}, ...],
"retryResponse":{"maxRetries":3,
  "retries":[{"condition":"not_recognized","action":"reprompt_sequence"},{"condition":"no_response","action":"repeat_prompt"}],
  "rePrompts":[{"type":"message","text":"Sorry, I did not recognise that. Can you repeat?"}]},
"transitions":[{"type":"intent","intent":"book_flight","target":"collect_trip_details"}, ...,
               {"type":"system_event","event":"onMaxRetries","target":"terminal_escalation"}]
```
Rules: every intent has an `intent` transition; unique `dtmfKey` per node; give 3-9 natural `phrases` per intent (include the exact words the prompt offers); keep ≤5 options; always an `onMaxRetries` target (usually escalation terminal). Retry actions seen: `reprompt_sequence` (uses `rePrompts`), `repeat_prompt` (replays node prompt, `rePrompts` may be `[]`). Conditions seen: `not_recognized`, `no_response`, `confirmation_rejected`. Fallback event `fallback` exists (Annapoorna) = any unmatched answer.
Yes/no or "another / main menu / end" follow-ups are just 2-3 intent menus (`rules_followup`, `Final_confirmation`).

### 2b. Multi-slot capture (slots) — deterministic form filling
```json
"slots":[{"label":"origin","type":"Text","validationPattern":"","variable":"origin","required":true,
          "prompt":{"type":"message","text":"Which city will you be flying from?"}}, ...],
"verifyResponse":{"prompt":{"type":"message","text":"I have you flying from {resource.origin} to {resource.destination} on {resource.travel_date}. Can I go ahead?"},
                  "responses":[{"response":"Confirmation","dtmfKey":"1","phrases":["yes","yeah","correct"]}]},
"retryResponse":{"maxRetries":3,"retries":[{"condition":"confirmation_rejected","action":"reprompt_sequence"}],"rePrompts":[...]},
"transitions":[{"type":"system_event","event":"success","target":"check_flights"},{"type":"system_event","event":"onMaxRetries","target":"terminal_escalation"}]
```
- Node `prompt` asks for all slots in one breath; per-slot `prompt` is asked only for what's still missing.
- `verifyResponse` reads back captured values and asks yes/no. A "no" triggers `confirmation_rejected` retry → rePrompt → re-collect. **Retry condition MUST be `confirmation_rejected` here.**
- `validationPattern`: regex string (e.g. `[1-9][0-9]{5}` for pincode); empty = none.
- Slot types seen: `Text`, `Number`. `variable` is a declared resource of same type.
- Free-text capture: one Text slot, `dtmfEnabled:false`, `allowInterruptions:false`, no intents, `responseTimeoutMs:10000` (see `collect_rule_question`).
- Put a "say main menu or press 0" hint in rePrompts (globals handle it).
- Optional node-level `defaultLanguage` + `ttsVoice` override (pair!) — used on `collect_changed_flight_details`.

## 3. collect_single_slot — one value with keypad limits
```json
{"type":"collect_single_slot","dtmfEnabled":true,"speechEnabled":true,"allowInterruptions":false,
 "dtmfConfig":{"minInputLength":1,"maxInputLength":4,"allowedDigits":"123456789"},
 "slots":[{"label":"bookingReference","type":"Number","variable":"bookingReference","required":true,"validationPattern":"","prompt":{"type":"message","text":""}}],
 "verifyResponse":{... "Is your booking reference {resource.bookingReference} ?" ...},
 "retryResponse":{"maxRetries":2,"retries":[{"condition":"not_recognized","action":"reprompt_sequence"}],"rePrompts":[...]},
 "transitions":[success→..., onMaxRetries→...]}
```
Exactly one slot. `dtmfConfig` = `minInputLength`, `maxInputLength`, `allowedDigits` — always set it when dtmfEnabled (otherwise no keypad limits). Teach the caller how to speak digits in the prompt ("one zero two four"). Note v9 `allowedDigits:"123456789"` excludes 0 — a bug if refs may contain 0; use `0123456789`.

## 4. crm_action — run tools (data/Apex)
```json
{"type":"crm_action","fillerPrompt":{"type":"message","text":"Let me check that."},
 "tools":[{ "name":"...", "fillerPhrase":"Still working on it.", "inputMap":{...}, "outputMap":{...} }],
 "transitions":[{"type":"system_event","event":"success","target":"next"}]}
```
Details in `actions-and-apex.md`. `fillerPrompt` spoken at start; each tool's `fillerPhrase` is spoken if it runs long. Only a `success` transition appears in v9 — there is **no error path**; a failing tool is not routed to escalation (design notes mention "onToolError → terminal_escalation" but the transition type was not seen in any exported flow; verify in the builder before relying on it). Design the Apex to return `isSuccess/errorMessage` + a spokenMessage so the next prompt can handle failure.

## 5. terminal — end + hand off
```json
{"apiName":"terminal_agent_transfer","type":"terminal","name":"Terminal Agent Transfer","nodeTimeoutSec":20,
 "description":"{\"exit\":\"transfer_agent\",\"outputs\":{\"reason\":\"transfer_agent\",\"transfer_type\":\"agent\",\"dnis\":\"8005551200\"}}",
 "flowIntent":"transfer_agent"}
```
- No `transitions`. `flowIntent` = routing label the host reads (v9: `end`, `emergency`, `transfer_agent`, `transfer_cancel_booking`; builder warns if absent).
- `description` is a JSON string `{exit, outputs{}}`; each output key must be in flow `outputs`. `transfer_type`+`dnis` drive a phone transfer; `reason` is the audit label.
- Typical set: escalation (`dnis` support line), agent transfer, emergency, task-done, cancel→agent. Keep ONE shared escalation terminal for all onMaxRetries.

## Patterns from v9
- Announce-after-action: `crm_action` → `play_prompt` that speaks `{resource.availabilityMessage}`.
- Read→act: `Get_flight` (getRecords by booking ref) → `booking_record_found` (read back details) → `manage_menu`.
- Create→fetch generated number: `createRecord` → output `recordId` → `getRecords` by Id → speak `bookingReference`.
- Cancel = log a Case via Apex then hand to agent terminal.
- "Anything else?" loop: `Final_confirmation` → `starting` (main_menu) or terminal.
