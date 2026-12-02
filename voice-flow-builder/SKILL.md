---
name: voice-flow-builder
description: Design, generate, validate, read and debug Salesforce Voice Flow Builder (VoiceWorkflowDefinition / VoiceWorkflowVersion, "voiceFlowBuilderHomeApp") IVR flows — nodes, intents, slots, DTMF, retries, CRM actions, Apex tools, terminals/outputs. Use when asked to create, modify, review, test or retrieve a voice flow / IVR flow / Thunderbird flow, or to wire Apex or record actions into one.
---

# Voice Flow Builder skill

Built from a full reading of `Thunderbird_Airlines_Voice_flow` v9 (34 nodes, every node type, Apex + standard CRM tools) plus the Scoot, Annapoorna and Leumi flows. The flow is a JSON document stored in `VoiceWorkflowVersion.metadataJson` (processType `V`, metadataSchemaVersion `1.0`).

**Reference flow for format/schema: `NewScootAirlinesVFB` / Thunderbird v9. Never use the cvs-caremark flow.**

## Files
- `references/schema.md` — every top-level field, config, resources, inputs/outputs, global intents
- `references/nodes.md` — all 5 node types, every property, defaults, patterns
- `references/actions-and-apex.md` — crm_action tools (getRecords/createRecord/updateRecord/Apex), inputMap/outputMap, Apex contract, egress limits
- `references/runtime-rules.md` — rules the builder's Issues panel does NOT catch (these break Live Test)
- `references/workflow.md` — end-to-end procedure: org read/deploy, validate, test, activate
- `scripts/validate.cjs` — static validator (`node validate.cjs flow.json`)
- `scripts/vf-read.sh` — pull a version's metadataJson from an org
- `templates/thunderbird_airlines_v9.reference.json` — complete working flow to copy from
- `apex-examples/*.cls` — three working invocable Apex classes + tests

## Procedure
1. **Clarify the call design** (ask only what's missing): main menu options, what data is collected, what systems are read/written (objects/Apex), terminal destinations (agent DNIS, emergency, done), language/voice.
2. **Draw the graph first** as a table: node apiName → type → transitions. Every path must end in a `terminal`. Reuse a "main menu" node (`starting`) as the target for global "go back".
3. **Generate JSON** from `references/nodes.md` patterns; start from the template, don't invent fields. Declare every variable in `resources` before using `{resource.x}`.
4. **Run `node scripts/validate.cjs flow.json`**; fix all ERR, review WARN.
5. **Apex/data actions**: create/deploy Apex per `actions-and-apex.md`; probe egress before designing callouts.
6. **Deploy as a new draft version, Live Test in the builder** (Test → Action: Live Test → Start). The Issues panel alone is not enough (see runtime-rules).
7. Report honestly what was static-checked vs live-tested.

## Cheat sheet
| Need | Node |
|---|---|
| Say something, continue | `play_prompt` (+ `success` transition) |
| Menu / yes-no / multi-field capture | `get_caller_intent` (`intents` XOR `slots`) |
| One number/text with DTMF limits | `collect_single_slot` |
| Read/write Salesforce data or call Apex | `crm_action` |
| End + hand off with outputs | `terminal` |

Transitions: `{"type":"intent","intent":"x","target":"n"}` · `{"type":"system_event","event":"success|onMaxRetries|fallback","target":"n"}`.
Variables: `{resource.name}` in prompts; `"resource.name"` in inputMap; `"response.path"` in outputMap.

## Known gaps in my knowledge (say so rather than guess)
- Writing a version back through the Metadata API was not exercised this session (reads were). Builder-UI import/paste is the proven path; verify any deploy script on a throwaway draft.
- Fields never seen in any of the 5 flows (e.g. other `system_event` names, other slot types than Text/Number, other `retries` conditions) are unverified — check the builder UI before using.
- Live-call behavior (ASR/TTS quality, barge-in) is untested by static validation.
