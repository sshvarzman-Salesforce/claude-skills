# Flow document schema (metadataJson)

Top-level keys (all present in v9): `config, entryNode, flowId, flowVersion, globalIntents, globalTransitions, inputs, metadata, nodes, outputs, resources`.
Org-read JSON of older flows lacked `flowId`/`_ui`; local exports may add them. Harmless.

## config (flow defaults)
| key | v9 value | notes |
|---|---|---|
| defaultLanguage | `en-US` | node-level `defaultLanguage` must be paired with `ttsVoice` |
| ttsVoice | voice id string (`aMSt68OGf4xUZAnLpTU8`) | opaque provider voice id |
| ttsProvider | `thb-tts` | |
| sttProvider | `speechfoundation` | |
| speechEnabled / dtmfEnabled | true / true | per-node values override |
| voiceConfidence | 50 | ASR confidence threshold (0-100); nodes may override |
| flowTimeoutSec | 500 | |
| maxSessionDurationSec | 600 | hard call cap |
| maxTurns | 40 | |

## entryNode
apiName of the start node; exactly one node has `"isStartNode": true` and it must equal `entryNode`.

## resources (variables)
`{"name","resourceType":"Variable","dataType":"Text|Number","isCollection":false}`. Only Text/Number seen. Every `{resource.x}`, slot `variable`, inputMap source and outputMap target must be declared. Slot `type` must equal the resource `dataType`. v9 declares 33.

## inputs / outputs
- `inputs: [{"name":"custname"}, ...]` — values passed in by the caller of the flow (e.g. Omni/phone routing). Declared names also usually exist as resources.
- `outputs: [{"name":"reason","label":"Output1"}, ...]` — values the flow returns on exit. Terminals set them via the JSON in `description` (see nodes.md). Declare every output key a terminal emits, or consumers get nothing.

## globalIntents + globalTransitions (available from every node)
```json
"globalIntents":[{"name":"go","phrases":["go","back","main menu","menu","go back"],"dtmfKey":"0"},
                 {"name":"Urgent","phrases":["urgency","emergency","talk to human rep"],"dtmfKey":"1"}],
"globalTransitions":[{"type":"intent","intent":"go","target":"starting"},
                     {"type":"intent","intent":"Urgent","target":"Emergency"}]
```
Every global intent needs a global transition. v9 uses `0`=main menu and `1`=urgent globally while node menus also use digits 0-5 (e.g. `manage_menu` uses `0` for agent). Which one wins on a clash was NOT tested — avoid reusing a global key inside a node's own intents.

## metadata._ui
`{"_ui": {"<apiName>": {"x":..,"y":..}}}` canvas coordinates. Optional; add for nodes so the canvas isn't stacked. Spacing used: ~500-600 px per column.
