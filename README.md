# Claude Code Skills

A collection of **167 Claude Code skills** for Salesforce development — Agentforce, Service Cloud, OmniStudio, Data Cloud, LWC, metadata, B2B Commerce, and more. Each skill is a self-contained folder with a `SKILL.md` (and optional `references/` and `assets/`) that Claude Code loads on demand.

## What is a skill?

A skill packages instructions, reference docs, and assets for a specific kind of task. When your request matches a skill's description, Claude Code loads it and follows its workflow. See the [Claude Code skills docs](https://docs.claude.com/en/docs/claude-code/skills) for details.

## Install

Skills live in `~/.claude/skills` (user scope, available in every project) or `.claude/skills` inside a project (project scope).

### Install all skills (user scope)

**macOS / Linux:**
```bash
git clone https://github.com/sshvarzman-Salesforce/claude-skills.git /tmp/claude-skills
mkdir -p ~/.claude/skills
cp -r /tmp/claude-skills/*/ ~/.claude/skills/
```

**Windows (Git Bash):**
```bash
git clone https://github.com/sshvarzman-Salesforce/claude-skills.git /c/tmp/claude-skills
mkdir -p ~/.claude/skills
cp -r /c/tmp/claude-skills/*/ ~/.claude/skills/
```

### Install a single skill

Copy just the folder you want into your skills directory:
```bash
cp -r /tmp/claude-skills/developing-agentforce ~/.claude/skills/
```

### Project scope instead of user scope

Drop the folders into `<your-project>/.claude/skills/` instead of `~/.claude/skills/` if you want the skills scoped to one repo (and checked in for your team).

## Verify

Restart Claude Code (or start a new session) and the skills appear in the available-skills list. You can invoke one explicitly with `/<skill-name>`.

## Skills included

167 skills, listed alphabetically:

- `activating-datacloud`
- `afcc-callback-routing-design`
- `afcc-callback-voicemail-setup`
- `afcc-inqueue-callback-experience`
- `afcc-queued-callback-ivr`
- `afcc-scheduled-callback-scheduler`
- `agentforce-observability-data`
- `agentforce-skills-research`
- `agentforce-voice-builder`
- `agentforce-testing-center`
- `agentforce-voice-expert`
- `ai-landing-page`
- `analyzing-omnistudio-dependencies`
- `applying-cms-brand`
- `applying-slds`
- `assigning-sra-via-flow`
- `authoring-serviceplanner-sra-topics`
- `authoring-solution-design-doc`
- `build-agentforce-service-demo`
- `building-contact-center-kpis-agentwork`
- `building-entitlements-slas`
- `building-mobile-apps`
- `building-nba-conversation-intelligence`
- `building-omnistudio-callable-apex`
- `building-omnistudio-datamapper`
- `building-omnistudio-flexcard`
- `building-omnistudio-integration-procedure`
- `building-omnistudio-omniscript`
- `building-sf-integrations`
- `building-system-context-agent-data-flows`
- `building-ui-bundle-app`
- `building-ui-bundle-frontend`
- `building-voice-asa-agent`
- `calling-prompt-templates-in-flows`
- `case-management-setup`
- `caturday`
- `community-share`
- `configuring-connected-apps`
- `connecting-agent-data-library`
- `connecting-channels-to-asa`
- `connecting-datacloud`
- `creating-b2b-commerce-store`
- `customer-advocate`
- `cvs-sra-tracking`
- `debugging-apex-logs`
- `deploying-metadata`
- `deploying-omnistudio-datapacks`
- `deploying-person-account-fields-via-contact`
- `deploying-ui-bundle`
- `developing-agentforce`
- `developing-datacloud-code-extension`
- `fetching-salesforce-docs`
- `generating-apex`
- `generating-apex-test`
- `generating-custom-application`
- `generating-custom-field`
- `generating-custom-lightning-type`
- `generating-custom-object`
- `generating-custom-tab`
- `generating-flexipage`
- `generating-flow`
- `generating-lightning-app`
- `generating-list-view`
- `generating-lwc-components`
- `generating-mermaid-diagrams`
- `generating-permission-set`
- `generating-ui-bundle-custom-app`
- `generating-ui-bundle-features`
- `generating-ui-bundle-metadata`
- `generating-ui-bundle-site`
- `generating-validation-rule`
- `generating-visual-diagrams`
- `getting-datacloud-schema`
- `go-to-bed`
- `good-morning`
- `handling-locked-standard-objects`
- `handling-sf-data`
- `harmonizing-datacloud`
- `impeccable`
- `implementing-ui-bundle-agentforce-conversation-client`
- `implementing-ui-bundle-file-upload`
- `integrating-b2b-commerce-open-code-components`
- `investigating-agentforce-architecture`
- `investigating-agentforce-d360`
- `linking-individuals-by-phone-in-flows`
- `managing-managed-event-subscription`
- `modeling-omnistudio-epc-catalog`
- `observing-agentforce`
- `orchestrating-datacloud`
- `pm-pretotype`
- `pm-pretotype-shared`
- `preparing-datacloud`
- `querying-soql`
- `replicating-omnichannel-routing-flows`
- `retrieving-datacloud`
- `reviewing-lwc-mobile-offline`
- `routing-inbound-messaging-to-agentforce-agent`
- `running-apex-tests`
- `running-code-analyzer`
- `sc-pdlc-audit`
- `scoping-agent-user-permissions`
- `searching-media`
- `segmenting-datacloud`
- `service-helpagent-coordinate`
- `sf-agent-api-citations`
- `sf-agent-api-integration-patterns`
- `sf-agent-api-messaging`
- `sf-agent-api-review`
- `sf-agent-api-session-lifecycle`
- `sf-agent-api-setup`
- `sf-agent-api-troubleshooting`
- `sf-agent-api-variables`
- `sf-clt-builder`
- `sf-hld-reviewer`
- `sf-instance-lookup`
- `sf-pbd-writer`
- `sf-prd-writer`
- `sf-prototype`
- `sf-service-ai-intake`
- `sf-service-case-management`
- `sf-service-console-productivity`
- `sf-service-csi`
- `sf-service-email-to-case`
- `sf-service-entitlements`
- `sf-service-field-service-handoff`
- `sf-service-incident-management`
- `sf-service-itsm-processes`
- `sf-service-knowledge`
- `sf-service-messaging-conversation-toolkit`
- `sf-service-miaw-client`
- `sf-service-models-api`
- `sf-service-omnichannel-routing`
- `sf-service-review`
- `sf-service-surveys`
- `sf-service-tooling-cicd`
- `sf-service-voice-digital`
- `sf-service-voice-runtime`
- `sf-service-voice-toolkit`
- `sra-action-setup`
- `sra-agent-debugger`
- `sra-analytics`
- `sra-config-analysis`
- `sra-config-analysis-shared`
- `sra-customer-interview`
- `sra-edge-cases`
- `sra-engineer`
- `sra-expert-shared`
- `sra-latency-research`
- `sra-nga-migration`
- `sra-pm-triage`
- `sra-recall`
- `sra-remember`
- `sra-review-learnings`
- `sra-setup-debug`
- `sra-subagent-generator`
- `switching-org`
- `testing-agentforce`
- `update-my-boss`
- `uplifting-components-to-slds2`
- `using-mobile-native-capabilities`
- `using-ui-bundle-salesforce-data`
- `ux-research-insights`
- `validating-slds`
- `voice-flow-builder`

### Recently added

**Solution Design Document (SDD) as a PDF** - `authoring-solution-design-doc` writes a delivery-grade Solution Design Document as one self-contained HTML file and renders it to PDF, following the **SDD PDF Design Guide (DK)**: navy and blue palette, cover panel with metadata table, KPI strip, two-column contents, the 13 standard sections plus Appendix A (metadata inventory) and B (field dictionary), status pills, callouts, and three hand-built inline-SVG diagrams (layered architecture, entity relationship diagram with crow's-foot on the many side, dependency graph). It ships the full guide (`references/`), a working fill-in template with every component (`assets/sdd-template.html`, plus an 11-page preview PDF), a headless-Chromium HTML-to-PDF script (`scripts/html_to_pdf.py`, Letter or A4) and a page-image script for the visual check (`scripts/pdf_to_png.py`). Its rules: counts and names come from the real environment, estimates are labelled indicative, and no secrets or customer data go in the document. **Verified:** the unfilled template renders to 11 clean pages with Edge on Windows; **not verified:** a full 15-25 page SDD built from a real org with it, and rendering on macOS or Linux.

- `authoring-solution-design-doc`

**Salesforce Voice Flow Builder (IVR flows as JSON)** - `voice-flow-builder` designs, generates, validates, reads and debugs Voice Flow Builder flows (`VoiceWorkflowDefinition` / `VoiceWorkflowVersion`, the voiceFlowBuilderHomeApp): the five node types (play prompt, get caller intent, collect single slot, CRM action, terminal), intents, slots, DTMF, retries, CRM actions and Apex tools, and terminals with outputs. It ships the reference docs (schema, nodes, actions and Apex, runtime rules the builder's Issues panel does not catch, workflow), a static validator (`node scripts/validate.cjs flow.json`), a script that reads a flow version from an org (`scripts/vf-read.sh`), a complete reference flow and a minimal starter template, and three working invocable Apex classes with tests. **Not verified:** writing a version back through the Metadata API (reads were; the builder UI import is the proven path), fields never seen in the five source flows, and live-call behavior (speech recognition, voice quality, barge-in); the skill says so.

- `voice-flow-builder`

**Callbacks on Salesforce Voice: in-queue, scheduled, and the routing design** - four skills built and tested together in an SDO org (Dec 2026). `afcc-queued-callback-ivr` builds the Omni-Channel IVR flow that reads the estimated wait and place in line, offers a callback (same number, or a different number read back and confirmed with one retry) and creates a Contact Request in its own queue that shares the voice calls' routing configuration, so callbacks and calls are served in arrival order (the caller keeps their place in line). `afcc-scheduled-callback-scheduler` builds a Calendly-style Callback Scheduler tab for the Service Console (30-minute slots, 5 callbacks per slot, interval labels, grayed full/past slots, reset button, optional contact and typed phone) plus the autolaunched booking flow that uses Route Work "Schedule work item routing" to push the callback into a Scheduled Callbacks queue when the slot starts. `afcc-callback-routing-design` explains the Omni-Channel ordering rules (priority, secondary priority, TargetAcceptDateTime, request time; queues do not matter), the two priority options for scheduled callbacks, a map of typical customer callback scenarios to built vs not built (chat after-hours, WFM slots, AI-agent booking, same-rep callbacks with a queue per agent, auto-dial, reporting), how to build each missing piece, and an Apex action that returns an agent's capacity percentage. Each skill ships a render script that rebuilds its flow from a JSON config (verified to reproduce the deployed flows), the metadata assets, test scripts and a gotchas list. **Not verified on a live call:** the full IVR call path, the keypad number entry, the spoken wait time, and a scheduled callback reaching a rep at its slot time; each SKILL.md lists exactly what was and was not tested. `afcc-inqueue-callback-experience` (added Dec 2026) is the in-queue experience: a main flow stamps the time the caller entered, offers a callback, then runs **Set In-Queue Experience** (which calls a second Omni-Channel flow) and Route Work; the in-queue flow loops, with no limit (a caller may wait as long as the queue needs), Get In-Queue Status (position and wait), a spoken callback offer (press 1) and hold music (Play Prompt, Media, 2 minutes), every Play Prompt in both flows with its timeout path enabled and connected to the next node (a caller who presses nothing times out and the flow continues), the first in-queue message reading the wait time and place in line with the callback offer added from the second message (so "press 1" is not repeated straight after the main offer), the wait time read even at 0 seconds, and any callback is routed with Route Work **requestedDateTime = the entry time** so it can keep the original place in line. It documents the exact syntax for calling the second flow and passing inputs (`flowParametersJson`), converting the entry date/time to **TEXT** and back (a direct merge of the DateTime gives local, minute-only text), activation order, the hold music node (the CLI could not deploy a Media prompt in the test org: deploy a placeholder, set the Media in Flow Builder) and a log of the mistakes fixed. `afcc-queued-callback-ivr` (1.3: timeout paths on all its prompts, Input Value Length on the keypad prompts) and `afcc-callback-routing-design` (1.1) were updated with pointers and the new platform facts. **Not verified on a live call:** the in-queue flow actually starting, `requestedDateTime` deciding the push order, and the behaviour of a very long hold.

- `afcc-callback-routing-design`
- `afcc-inqueue-callback-experience`
- `afcc-queued-callback-ivr`
- `afcc-scheduled-callback-scheduler`

**AFCC callbacks + voicemail setup (guided)** - a four-phase, checklist-driven setup of IVR callbacks and caller voicemail on Agentforce Contact Center Native Voice (Salesforce Voice). The caller presses 1 for a callback, the Contact Request is routed through a callback queue to the next available rep, and an optional voice message is recorded, transcribed and summarized by an AI prompt (with a reason) onto the Contact Request. Starts with a read-only audit (PASS / FAIL / UNKNOWN per prerequisite), then prerequisites, callback, voicemail and a final test matrix (T1-T8); small reversible changes with dry-run deploys, and a human places the test calls. Ships `scripts/audit_org.py` (read-only audit), `scripts/render_callback_flow.py` (renders the Omni-Channel flow for your org from a JSON config), the summary flow and prompt template, and a lessons file. Not in v1: scheduled callbacks, preview/auto-dial, a different callback number, voicemail by email. Needs the `sf` CLI logged in to the target org, Python 3 and admin rights; try it on a demo/sandbox org first.

- `afcc-callback-voicemail-setup`

**Populating Agentforce Observability dashboards (STDM data)** — how Agentforce Observability (Analytics + Optimization → Insights / Sessions & Intents) gets its data from the Session Tracing Data Model (STDM), and the ways to seed synthetic, industry-specific sessions that render correctly and tell a deliberate quality story. Covers the `SDO_Agentforce_Observability` QBrix architecture (custom objects → SalesforceDotCom data streams → Data Kit DMO mappings) AND the non-SDO path (push synthetic STDM rows straight into the `ssot__AiAgent*__dlm` DMOs via the Data Cloud Ingestion API, for trial/sandbox/demo orgs that can't install the QBrix). Distinct from `observing-agentforce`, which READS/analyzes STDM traces to debug production agents — this one POPULATES them. Ships a Python reference impl (`dc_client.py`, `seed_reference.py`, `stdm_schema.py`) and playbooks for non-SDO ingestion, onboarding, the semantic model, and rebranding the seeder.

- `agentforce-observability-data`

**Person Account custom fields — create on Contact, read the `__pc` mirror** — the reusable mechanics for adding a custom field to a Person Account without the classic split-field mistake. Author the person attribute on **Contact**; Salesforce auto-materializes it on **Account** as a `__pc`-suffixed field (e.g. `Member_Status__c` → `Account.Member_Status__pc`), immediately queryable via SOQL and REST/Bulk API and referenceable in Flow — you never author the Account-side field. Covers why creating it on Account directly is wrong, the one exception (roll-up summaries must live on the master Account), FLS on the Contact source field, placing it on BOTH Contact and Account page layouts, and — from a Person Account's Contact record in a Flow — traversing `Contact.AccountId → Account` (the person self-lookup) to read `__pc`/roll-up/Account-only fields in system mode. Includes the deploy/verify recipe and a worked OMERS-pension example.

- `deploying-person-account-fields-via-contact`

**Link an individual to a conversation by phone (in a Flow)** — the reusable pattern for resolving *who* a caller/chatter/emailer is and stamping them onto the conversation record. In a Flow, take the phone/ANI off a `VoiceCall` (`FromPhoneNumber`/`ToPhoneNumber` keyed on `CallType`), `MessagingSession`, or `Case`, run the OOB `findMatchingIndividuals` action (`searchTerm`/`searchFields="Phone"`/`searchObject`) against Contact / Person Account / Lead, size the returned `contactIds` collection with the `AssignCount` operator (the metadata enum for the UI's "Equals Count" — `EqualsCount` fails deploy), branch 0 / 1 / >1, and on exactly one match set the host lookup (`Contact__c`) + `RelatedRecordId`. Zero/multiple write an info Long-Text message and latch a filterable Checkbox (formulas can't reference Long Text Area, so the checkbox is flow-set). Ships the verified, deployed `VoiceCall_Match_Caller` flow as a template.

- `linking-individuals-by-phone-in-flows`

**Inbound messaging → Agentforce routing** — the INBOUND counterpart to `replicating-omnichannel-routing-flows`: stand up an In-App/Web chat that lands on an ASA agent end to end — the RoutingFlow (resolves Contact from a pre-chat phone, links it to the `MessagingEndUser` parent, `routeWork` routingType=Copilot → BotDefinition), the EmbeddedMessaging `MessagingChannel` with a custom pre-chat phone parameter, and the `EmbeddedServiceConfig` deployment (with the Setup-provisioned ChatterNetworkPicasso site caveat). Ships verified, deployable template XML for all three artifacts.

- `routing-inbound-messaging-to-agentforce-agent`

**ServicePlanner (SRA) topics with real actions** — build a classic ServicePlanner Service Rep Assistant into a multi-topic guided-resolution assistant AND attach a real prompt-template/flow action to a topic. The non-obvious lesson: a ServicePlanner `GenAiPlannerBundle` DOES accept custom `generatePromptResponse`/`flow` actions, but only as per-topic `<localActions>` (with a matching per-topic `<localActionLinks>`) — a top-level `<plannerActions>` throws the opaque `ErrorId (-1341094778)`. Covers the decomposed bundle shape, the numbered `Step N:` instruction convention (HTML/bold + per-step customer scripting), per-topic knowledge actions, action-name uniqueness, `localActions/<topic>/<action>/schema.json`, and the deactivate → deploy → reactivate lifecycle.

- `authoring-serviceplanner-sra-topics`

**Assigning which SRA is shown (multi-agent assignment flow)** — the OPTIONAL *Define Your Multi-Agent Assignment Criteria* autolaunched flow that decides which ServicePlanner SRA appears on a live VoiceCall / MessagingSession / Case, keyed on that record's fields. The whole contract is two variables: an input String named exactly `recordId`, and one output String whose **value must be the SRA's agent API name** (`BotDefinition.DeveloperName`, not a label/Id). Covers the exact variable shapes, per-channel object differences, building one from scratch, and scaling an existing flow to a new brand/SRA.

- `assigning-sra-via-flow`

**Agentforce Service Agent (ASA) build suite** — hard-won patterns from an end-to-end voice ASA build (system-context data flows, agent-user permissions, data-library wiring, locked-object workarounds, channel connection, and the end-to-end playbook). The playbook now states two hard rules learned the hard way: **prompt templates are for DATA READS ONLY** (create/modify/delete must be autolaunched Flows), and **every agent action needs ≥1 input parameter** (the `Input:ContactID`-hardcoded-to-the-demo-persona pattern; a zero-input action throws the Simulator's "missing input parameters" error):

- `building-system-context-agent-data-flows`
- `scoping-agent-user-permissions`
- `connecting-agent-data-library`
- `handling-locked-standard-objects`
- `connecting-channels-to-asa`
- `building-voice-asa-agent`

**Connecting voice + messaging channels to an ASA** — the connect-the-channels map: how a live VOICE call and an in-app/web MESSAGING chat get INTO the agent (inbound omni-flow → `routeWork` routingType=Copilot → BotDefinition) and how the agent hands a conversation OUT to a human — to a QUEUE, a SKILL, or DIRECT to a specific rep — on `@utils.escalate`. Nails the two perennial mistakes: (1) messaging escalation binds in the agent `.agent` metadata but VOICE binds only in Setup (never metadata); (2) messaging must use the messaging escalation flow, never the voice one. Points at the deep-dive skills that carry the deployable XML.

- `connecting-channels-to-asa`

**Contact-center KPIs from the AgentWork object** — build accurate Speed-to-Answer (ASA), Abandoned, and Accepted-by-a-genuine-HUMAN KPIs on `VoiceCall` and `MessagingSession`, driven off `AgentWork`. Covers the custom fields (`Entered_Queue_Timestamp__c`, `Accepted_By_Human_Timestamp__c`, `Abandoned__c`, the `Speed_To_Answer_Seconds__c` formula), the record-triggered AgentWork stamping flow, and the whole reason it's hard — the **double-accept problem**: an escalated conversation produces TWO accepted AgentWork rows (first the bot/ASA/Omni leg as an Automated Process user, then the real human), so the human stamp must gate on `UserType='Standard'` AND `Profile.Name != 'Einstein Agent User'`. Includes the acceptor-User-lookup pattern and the auto-store-vs-`queriedFields` runtime-fault gotcha.

- `building-contact-center-kpis-agentwork`

**Service Cloud implementation-pattern suite:**

- `service-helpagent-coordinate`
- `sf-service-ai-intake`
- `sf-service-case-management`
- `sf-service-console-productivity`
- `sf-service-csi`
- `sf-service-email-to-case`
- `sf-service-entitlements`
- `sf-service-field-service-handoff`
- `sf-service-incident-management`
- `sf-service-itsm-processes`
- `sf-service-knowledge`
- `sf-service-messaging-conversation-toolkit`
- `sf-service-miaw-client`
- `sf-service-models-api`
- `sf-service-omnichannel-routing`
- `sf-service-review`
- `sf-service-surveys`
- `sf-service-tooling-cicd`
- `sf-service-voice-digital`
- `sf-service-voice-runtime`
- `sf-service-voice-toolkit`

## Agents

In addition to skills, this repo ships **15 general-purpose subagents** under `agents/`. These are Claude Code **subagents** (not skills): each is a single `.md` file with `name` / `description` / `tools` / `model` frontmatter that installs into `~/.claude/agents/` (user scope) or `<project>/.claude/agents/`. They are generic software-engineering personas (not Salesforce-specific) and are vendored from the MIT-licensed [qepting91/claude-agent-suite](https://github.com/qepting91/claude-agent-suite).

Install (user scope):
```bash
mkdir -p ~/.claude/agents
cp /c/tmp/claude-skills/agents/*.md ~/.claude/agents/
```

- `astro-expert` — AstroJS, Static Site Generation, Islands Architecture.
- `backend-engineer` — Scalable API design, database optimization, caching, messaging.
- `frontend-architect` — Semantic HTML5, modern CSS3 (Grid/Flexbox), WCAG accessibility.
- `go-expert` — High-concurrency Go systems, microservices, CLI tools.
- `mongo-architect` — MongoDB NoSQL schema design, Aggregation Framework, indexing.
- `mysql-expert` — MySQL/InnoDB internals, schema optimization, SQL tuning.
- `node-engineer` — Node.js runtime, event loop, async JavaScript/TypeScript.
- `postgres-dba` — PostgreSQL administration, EXPLAIN ANALYZE, performance.
- `powershell-automator` — PowerShell scripting and Windows / PowerShell Core automation.
- `prompt-engineer` — LLM prompt and system-prompt optimization.
- `python-architect` — Modern Python (3.10+), asyncio, Pydantic/Mypy, FastAPI/Django.
- `secure-code-reviewer` — Vulnerability detection and security anti-pattern review.
- `security-engineer` — Threat modeling, secure architecture, vulnerability assessment.
- `streamlit-expert` — Streamlit data apps, interactive dashboards.
- `ux-ui-designer` — User-centered design, accessibility, responsive interfaces.

## Notes

- Each skill folder is self-contained — you can install any subset.
- Skills are instructions and reference material, not executable programs; they contain no secrets or credentials.
- The `agents/` subagents are vendored from the MIT-licensed qepting91/claude-agent-suite; they are generic (non-Salesforce) dev personas and do not count toward the skill total above.
