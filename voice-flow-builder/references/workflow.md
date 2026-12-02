# End-to-end workflow

## Identify / read an existing flow
- URL `...voiceFlowBuilderHomeApp.app?flowId=1quXXXX&versionId=1qvXXXX`: `flowId` = VoiceWorkflowDefinition Id (Tooling API: `sf data query -t -q "SELECT Id,DeveloperName,MasterLabel FROM VoiceWorkflowDefinition WHERE Id='1quSM00000009mT'"`; plain SOQL says INVALID_TYPE). `versionId` = VoiceWorkflowVersion Id.
- List versions: `scripts/vf-read.sh <org> list | rg <DeveloperName>` (fullName is `<DeveloperName>#<n>`).
- Pull: `scripts/vf-read.sh <org> 'Thunderbird_Airlines_Voice_flow#9' flow.json` (status A = active, O = obsolete, draft otherwise).
- Use whichever authenticated sf org alias you have (`sf org list`).
- Browser: the builder needs an authenticated session; the Metadata API route above doesn't.

## Author
1. Copy `templates/starter_minimal.json` or the Thunderbird reference; rename apiNames; keep `config` unless voice/language changes.
2. Add resources first, then nodes, then transitions, then `metadata._ui` coordinates, then `outputs` for every terminal output key.
3. `node scripts/validate.cjs flow.json` → 0 errors.

## Deploy / test
- Proven path: paste/import the JSON into a new draft version in the builder (Voice Flow Builder), fix Issues panel, then **Test → Live Test → Start**. Use keypad digits for menus; free-text slots need the mic.
- Metadata API write (`conn.metadata.create/update('VoiceWorkflowVersion', {fullName:'Flow#N', masterLabel, metadataJson: JSON.stringify(flow), metadataSchemaVersion:'1.0', processType:'V', status:'D'?})`) is UNVERIFIED — try on a throwaway flow only, and confirm the status values accepted.
- Apex: `sf project deploy start -o <org> -d apex/` then check `/actions/custom/apex`.
- Activation/routing (attaching the flow to a phone number / channel) is outside what was inspected; do it in Setup.

## Review checklist (what past reviews flagged)
Dead-end-after-one-mumble (use retries not instant `fallback`), single goodbye for all failures (offer agent transfer), hard-coded demo answers, collected-but-unused fields (e.g. pincode), outputs undeclared, terminals without flowIntent, no fillerPrompt on actions, allowedDigits missing 0, slot prompts empty, PLACEHOLDER nodes left in.
