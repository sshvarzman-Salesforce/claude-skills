# Rules the Issues panel does not enforce (confirmed on sdb10s)

1. **Slot-node retry condition (get_caller_intent with `slots`)**: `retryResponse.retries[].condition` must be `confirmation_rejected`. `not_recognized` passes the Issues panel but Live Test fails the whole flow: "Invalid voice flow configuration", 0 nodes tested. `not_recognized` is fine on intent-only nodes. (`collect_single_slot` with `not_recognized` is used in active v9 and works.)
2. **Apex tool needs** `"actionType":"custom","customActionType":"apex"` beside `name` (= Apex class name). Without it: `Invalid Action Type: <Class>` (404). Standard tools (`getRecords`, `createRecord`, `updateRecord`) don't take these.
3. **Free-text capture** (a name, a question) must be a *slot*, not an intent: `get_caller_intent`, one Text slot, `speechEnabled:true`, `dtmfEnabled:false`, `allowInterruptions:false`, **no `intents`**. Keypad Live Test cannot drive these (mic blocked in the "drive" tab).
4. Node-level `defaultLanguage` and `ttsVoice` must come as a pair.
5. A `crm_action` needs a `success` transition; `play_prompt` needs `success`.
6. Terminals: no transitions.
7. Simulate has no results UI in this build — use Live Test (Test → Action: Live Test → Start).
8. Missing `fillerPrompt` on a crm_action = dead air while it runs; add one.
9. After every generated flow: check slot-node retry conditions, run validate.cjs, then Live Test.
