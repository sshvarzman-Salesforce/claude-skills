---
name: asa-enhanced-chat-clt
description: Build and wire Custom Lightning Type (CLT) cards for a CUSTOMER-FACING Agentforce Service Agent (ASA, Agent Script .agent) on the Enhanced Chat v2 channel. TRIGGER when the user builds, fixes or reviews cards for an ASA / customer chat / Enhanced Chat / "ASA for Chat" agent, asks which CLT channel to use, or edits a CLT's UI Configuration channel. Covers: the CLT channel is Enhanced Chat v2 (enhancedWebChat/ folder), NOT the messaging channel; the exact bundle layout; how the Agent Script YAML binds a CLT output; display flags; variable bindings; verification. Also covers (added 2026-12-09): allowing customer FILE UPLOADS in the chat (Agent Script `config.file_upload.mode`: auto / managed / disabled / error, there is no "always"; plus the one instruction sentence the agent needs) and the safe way to publish a NEW VERSION of a live ASA script (retrieve the live bundle first, validate, publish, activate once with --version, retest). TRIGGER also on "allow file upload", "attachments in the chat", "file_upload", "publish a new agent version", "update the agent script". DO NOT TRIGGER for rep-facing Service Rep Assistant (ServicePlanner) cards, use sf-clt-builder and its Card Kit for those.
---

# CLT cards for a customer-facing ASA on Enhanced Chat v2

Learned 2026-10-25 on org `BWAMIDOOctober2026`, agent `Demo_ASA_With_CLT_for_Messaging` (Coastline Bank), after the user corrected the earlier guidance in `sf-clt-builder`.

## The rule that was wrong before

**The CLT channel for a customer-facing ASA is "Enhanced Chat v2". It is not the messaging channel.**

- The *session* may arrive over Messaging (MessagingSession, `@MessagingSession.*` linked variables), but the *CLT UI Configuration channel* is a separate setting and must be **Enhanced Chat v2**.
- In Setup: **Setup > Lightning Types > the type > UI Configuration tab > Channel dropdown = "Enhanced Chat v2"**, then the **Editor** and **Renderer** sub-tabs (Override Option "Editor Override", Input Component "Standard" is the default editor).
- In metadata that channel is the folder **`enhancedWebChat/`**. The platform's own deploy error lists every allowed artifact in a Lightning Type bundle (captured by dry-run, 2026-10-25):

```
editor.json
renderer.json
lightningDesktopGenAi/editor.json    lightningDesktopGenAi/renderer.json     (Lightning Experience / Service Console panel, SRA)
lightningMobileGenAi/editor.json     lightningMobileGenAi/renderer.json      (mobile)
enhancedWebChat/editor.json          enhancedWebChat/renderer.json           (Enhanced Chat v2, customer-facing)
experienceBuilder/editor.json                                                  (Experience Builder, editor only)
```

Any other folder name (`enhancedChatV2/`, `experience/`) fails with "The artifact renderer.json isn't allowed in this bundle". Use `sf project deploy start --dry-run` to test a layout without changing the org.

An ASA type that has only `lightningDesktopGenAi/` silently falls back from Enhanced Chat v2 to the desktop config. Do not rely on that for an ASA: configure the Enhanced Chat v2 channel explicitly.

## HARD REQUIREMENT: give the "Einstein Agent User" PROFILE access to every Apex class

Every Apex class the chat agent or its cards touch must be granted to the **Einstein Agent User profile** (the profile of the agent's `default_agent_user`, for example `serviceagentagentforce...@example.com`), not only to admins or a permission set. Without it the card renders but buttons do not submit, actions return nothing, or reads come back empty (the Einstein Agent User license makes Apex hit "Access to entity ... denied" otherwise). Do this every time you add or rename an action class, in the same deploy.

- Which classes: each `apex://` action class, plus any class an LWC calls imperatively, plus the shared helper/builder classes the action calls (`...ReadSupport`, `...CardBuilder`, services). The DTO class is harmless to include.
- Grant it by metadata (works in the same deploy as the class):

```xml
<!-- profiles/Einstein Agent User.profile-meta.xml -->
<Profile xmlns="http://soap.sforce.com/2006/04/metadata">
    <classAccesses><apexClass>CoastlineListMyCardsAction</apexClass><enabled>true</enabled></classAccesses>
    <!-- one classAccesses per class -->
</Profile>
```

  Or in Setup: Apex Classes > the class > Security > add "Einstein Agent User". Also grant the Admin and System Administrator profiles so reps and admins can test.
- A permission set carrying the same grant is fine as a backup (this org uses `Coastline_SRA_Apex_Access`), but the profile grant is the one verified to unblock card submission in Enhanced Chat v2.
- Verify, do not assume:

```bash
sf data query -o <org> -q "SELECT COUNT() FROM SetupEntityAccess WHERE SetupEntityType='ApexClass' AND Parent.Profile.Name='Einstein Agent User'"
sf data query -o <org> -q "SELECT Username, Profile.Name FROM User WHERE Username='<default_agent_user>'"   # confirm it really is the Einstein Agent User profile
```

  Check there are several Einstein Agent Users in an org (ASA, SRA, digital agent); they share the one profile, so one profile grant covers all of them.

## CLT bundle for an ASA type

```
lightningTypes/<typeName>/
  <typeName>.lightningType-meta.xml        # real XML, masterLabel required
  schema.json                              # title, description (<=255 chars, with show_command sentence), "lightning:type": "@apexClassType/c__<DtoClass>"
  enhancedWebChat/renderer.json            # {"renderer":{"componentOverrides":{"$":{"definition":"c/<lwc>"}}}}
```

- Keep ASA (customer) types separate from SRA (rep) types. Customer cards must not carry rep-only fields. Example in this org: ASA `coastlineCardOutput` (LWC `coastlineCard`) vs SRA `coastlineSra*Output` types (LWC `csraCard`, `lightningDesktopGenAi/`).
- If one type must serve both, keep both folders and strip internal fields from the payload.
- The DTO is one `@AuraEnabled global String cardJSON` field (the Setup preview shows "Input Object > cardJSON"). The Apex action returns the DTO inside its Response.
- LWC target is `lightning__AgentforceOutput`; in Enhanced Chat v2 the write-back API is `this.configuration?.util.sendTextMessage(...)` (see `sf-clt-builder` guides/surfaces.md). Do not use `copytochat`/`acc:execute` (SRA only).

**Verify the channel actually saved.** A change made in the Setup UI only exists once saved; retrieve the bundle and look for `enhancedWebChat/renderer.json`:

```bash
sf project retrieve start -m LightningTypeBundle:<typeName> -o <org>     # sourceApiVersion 66.0 or 68.0 both return channel folders
```

(On 2026-10-25 the retrieved `coastlineCardOutput` still had only `lightningDesktopGenAi/`; the user's Enhanced Chat v2 selection had not been saved yet.)

## Agent Script (`.agent`) wiring for a card action

Retrieve the live agent with API 66 (`AiAuthoringBundle` type):

```bash
sf project retrieve start -m AiAuthoringBundle:<AgentDevName> -o <org>     # sourceApiVersion 66.0
```

File sections, in order: `system` (instructions, welcome/error messages), `config` (agent_label, agent_template `SvcCopilotTmpl__AgentforceServiceAgent`, developer_name), `access.default_agent_user`, `variables`, `language`, `knowledge`, `start_agent <router>`, then one `subagent <name>:` per topic with `reasoning.instructions: ->`, `reasoning.actions`, and an `actions:` definition block.

**Variables.** `linked string` variables are bound to records the platform supplies: `@MessagingSession.Id` (RoutableId), `@MessagingSession.EndUserAccountId`, `@MessagingEndUser.ContactId`, `@MessagingSession.ChannelType`, and for voice `@VoiceCall.Id`, `@VoiceCall.Contact__c`, `@VoiceCall.RelatedRecordId`. `mutable string` variables are the agent's own state. Give the router one place that normalises both channels into `Final*` variables, then pass only those to every action:

```yaml
start_agent agent_router:
    reasoning:
        instructions: ->
            if @variables.VoiceCallId is not None:
                set @variables.FinalSessionID = @variables.VoiceCallId
                set @variables.FinalChannel = "voice"
                set @variables.FinalAccountID = @variables.RelatedRecordId
            if @variables.RoutableId is not None:
                set @variables.FinalSessionID = @variables.RoutableId
                set @variables.FinalChannel = "messaging"
                set @variables.FinalAccountID = @variables.EndUserAccountId
```

Rules from the project memory still apply: no nested `if`; test linked vars with `is not None`, not `!= ""`.

**Action definition for a card (Apex).**

```yaml
actions:
    get_recent_transactions:
        description: "... The output of this action is always renderable, always use show_command."
        label: "Get Recent Transactions"
        target: "apex://CoastlineGetRecentTransactionsAction"
        inputs:
            sessionId: string
                is_required: True
                is_user_input: False            # bound from FinalSessionID, never asked
            lastFour: string
                is_required: True
                is_user_input: True             # the only thing the customer supplies
        outputs:
            card: object
                complex_data_type_name: "c__coastlineCardOutput"   # c__ + the Lightning Type FOLDER name
                is_displayable: True
                filter_from_agent: True          # planner must not narrate the card JSON
            success: boolean
                is_displayable: False
                filter_from_agent: False
            status: string                       # ok / Not verified / Not found ...
                filter_from_agent: False
            plannerSummary: string               # one line of real numbers the planner may read
                filter_from_agent: False
            shownCount: object
                complex_data_type_name: "lightning__integerType"   # integers must be declared as object + lightning__integerType
```

And in the subagent's `reasoning.actions`, bind the inputs: `with sessionId = @variables.FinalSessionID`, `with accountId = @variables.FinalAccountID`, `with lastFour = ...` (the `...` means the model fills it from the conversation), and `available when @variables.isVerified == True` to gate by state. Capture output into state with `set @variables.recentActivity = @outputs.plannerSummary`.

Other targets seen in the same agent: `flow://<FlowApiName>` (OTP, lock/unlock, order), `generatePromptResponse://<Template>` (inputs are `Input:<name>`).

**Three places carry the show-the-card language** (a missing one lowers the render rate): the action `description` ("always use show_command"), the output `description` ("Do NOT convert to text"), and the LT `schema.json` description. Add the subagent instruction "when an action returns a card it is shown as it is; never rewrite its rows as text".

**Keep one planner-visible output** (`status`, `plannerSummary`, `success` with `filter_from_agent: False`) or the planner apologises even when the card rendered.

## File uploads in the chat (`config.file_upload`)

The `config` block takes an optional `file_upload` sub-block (docs: `developer.salesforce.com/docs/ai/agentforce/guide/ascript-blocks.html#allowed-mode-values`):

```yaml
config:
    agent_label: "Gallagher ASA Chat"
    developer_name: "Gallagher_ASA_Chat"
    file_upload:
        mode: "auto"                 # required when the block is present
        message: "Try again."        # optional; shown when an upload is rejected (mode: error)
```

| `mode` | Meaning |
|---|---|
| `auto` | Default. Uploaded files are made available to the agent. **This is "allow uploads".** |
| `managed` | Fine-grained control: slice `@system_variables.uploaded_files[0:5]` into individual subagents. |
| `disabled` | Uploads are rejected, nothing is shown to the customer. |
| `error` | Uploads are rejected and treated as an error; `message` is shown, or Agentforce generates one. |

- **There is no `always` value.** A script with no `file_upload` block behaves as `auto`; set it explicitly so the intent is visible and reviewable.
- **The mode does not change what the model says.** Verified 2026-12-09 on `Gallagher_ASA_Chat` (GallagherOrg): with only `mode: "auto"`, the agent answered "I can't accept uploads here" to "Can I upload a photo?". After one added sentence in `system.instructions`, it answered "Yes, you can upload a photo ... please go ahead and attach the file": *"Customers can attach photos and documents in this chat. Never tell a customer that uploads are not supported: if they want to send a file, invite them to attach it, and when one arrives, thank them and keep helping."* Add the sentence together with the mode; do not promise that the agent can read the file's contents.
- **Real upload test (2026-12-09, Playwright on the Help Center chat):** the platform accepts and stores the file (stream `Attachments` / `CompletedAttachmentUploadResult`, a ContentVersion with the PDF mime type), but the agent answered within a second that it could not process the file, in different words each run. Nothing in the script reads `@system_variables.uploaded_files` and no action or prompt template opens a file, so the agent cannot use the content under any `mode`. To make it read a PDF or image, add a Prompt Builder flex template with a File input exposed as an agent action and feed it `@system_variables.uploaded_files[0].id` (not built here). Do not demo "upload a document and the agent reads it" without that action.
- **Not verified:** which part of the refusal is the platform and which is the model, and whether the Embedded Service Deployment has its own attachment setting in Setup that this block does not change; if the paperclip is missing in the chat, look there.

## Changing a live ASA script (new version, safely)

1. **Retrieve the live bundle first.** The local `.agent` is often stale: someone edited the agent in Agent Builder (the Gallagher chat agent's local copy lacked a whole `connection messaging` block that was live). Check the versions, then retrieve into a folder INSIDE the project (the output dir must be inside the project):
   ```bash
   sf data query -o <org> -q "SELECT VersionNumber, Status FROM BotVersion WHERE BotDefinition.DeveloperName='<Agent>' ORDER BY VersionNumber"
   sf project retrieve start -m AiAuthoringBundle:<Agent> -o <org> --output-dir _live      # returns <Agent>_<N>, the live version
   ```
   Back up the old local file, copy the retrieved `.agent` over `force-app/.../aiAuthoringBundles/<Agent>/<Agent>.agent` (the local `bundle-meta.xml` stays without a `<target>`), and `diff` them so you know what you would have dropped. Do not regenerate the agent from an old generator script over it.
2. Edit the script, then:
   ```bash
   sf agent validate authoring-bundle --api-name <Agent> -o <org>
   sf agent publish  authoring-bundle --api-name <Agent> -o <org>        # creates version N+1
   sf agent activate --api-name <Agent> --version <N+1> -o <org>          # ONCE, always with --version
   ```
   After publish the new version came out **Inactive** with the old one still Active (2026-12-09, twice); earlier it was once already Active. Query `BotVersion` after each step; a second `activate` without `--version` can re-activate an older version.
3. **Prove it:** retrieve again and grep for the change, then `sf agent preview start --api-name <Agent>` (the published agent, not `--authoring-bundle`), `preview send -u "..."`, `preview end`. A preview has no messaging session, so questions that need the customer's profile answer "I cannot find a profile linked to this chat" (expected, not a regression).
4. Windows Git Bash: the `sf` shim broke on quoted `-q` queries ("'C:\Program' is not recognized"); call the node launcher instead: `"/c/Program Files/sf/client/bin/node.exe" --no-deprecation "/c/Program Files/sf/client/bin/run.js" <args>`. When comparing a skill folder with its git working copy use `diff --strip-trailing-cr` (the checkout is CRLF).

## Put "ask first" rules in the action, not only in the instructions

Verified 2026-12-09 on Gallagher (ID cards for a policy with two vehicles): an instruction such as "ask which vehicle" is followed most of the time, not always, and an action that sends something to the customer should not rely on it. Check the precondition inside the Apex action (chat) or flow (voice) before anything is sent or recorded, and return a clear refusal the planner must follow: `success=true`, a status such as `Vehicle needed`, no card, and a `plannerSummary` that says what was NOT done, what to ask, and "never say it was sent". Test it with an Apex test (blank and unknown value refuse, a valid value goes through). Keep the instruction too: it makes the agent ask first so the refusal is rarely hit.

## Go-live checklist

1. LT bundle has `enhancedWebChat/renderer.json` (retrieve to confirm it saved). Smoke-test the Apex action itself first (anonymous Apex), then the card in the live chat; first render can need a second try.
2. The LWC is deployed, `isExposed=true`, target `lightning__AgentforceOutput`.
3. **The Einstein Agent User profile has Apex class access to every action, helper and LWC-called class** (see the HARD REQUIREMENT section above; a permission set alone was not enough in ECv2 field tests). Also in `sf-clt-builder` "ECv2 go-live gate".
4. The Embedded Service Deployment is hosted on the Experience Cloud site and **republished after any agent or CLT change**.
5. Customer-safe payload: no rep-only fields on an ASA type.
6. If customers should send files: `config.file_upload.mode: "auto"` plus the instruction sentence (see the file upload section), and check the deployment's attachment setting.

## Related

`sf-clt-builder` (generator, Card Kit for SRA), `agentforce-lightning-types` (ECv2 runtime/debug), `calling-prompt-templates-in-flows`. Project memory: Coastline demo notes (agent actions as system-mode flows/Apex, Agent Script gotchas).
