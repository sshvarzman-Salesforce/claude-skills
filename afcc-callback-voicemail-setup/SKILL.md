---
name: afcc-callback-voicemail-setup
version: 1.0
description: Guided, checklist-driven setup of IVR callbacks and caller voicemail (Capture Voice Message) for Agentforce Contact Center Native Voice (Salesforce Voice) in a Salesforce org. Use when asked to set up, demo, audit or troubleshoot callbacks, contact requests, Omni-Channel voice flows, or voicemail with transcript/AI summary on AFCC. Walks four phases - prerequisites, callback, voicemail, final testing - verifying the org at each step and offering the user choices and test points.
---

# AFCC callback + voicemail setup (guided) - v1.0

## Overview (read this to the user at the start, in plain words)
**What this does.** Sets up a better experience for callers who reach your Salesforce Voice number (Agentforce Contact Center, Native Voice) when no rep is available:
1. **Callback** - the IVR offers "press 1 and we'll call you back". The caller's number is saved as a Contact Request in a callback queue and Omni-Channel routes it to the next available rep, who accepts it and dials the customer.
2. **Voicemail** - after pressing 1 the caller can leave a short voice message. It is recorded and transcribed, an AI prompt summarizes it and picks a reason (Billing, Order, ...), and the transcript and summary appear on the Contact Request, so the rep knows why the customer called before dialing.
Optionally the caller is greeted by name and the Voice Call is linked to the matching Contact.

**What is NOT in v1:** scheduled callbacks, a separate preview/auto-dial switch, confirming a different callback number, voicemail by email, personal voicemail boxes (scheduled callbacks and dial mode are planned for v2).

**How we will work (about 1-2 hours plus a few test calls).** I go one phase at a time and check your org before changing anything:
- **Preflight** - I ask for the org alias, who is building, and your choices (names, when to offer a callback, number of attempts, voicemail yes/no, language). I then run a read-only audit that reports PASS / FAIL / UNKNOWN for each prerequisite. Nothing is changed yet.
- **Phase 1 - Prerequisites:** I explain each gap and fix what metadata can fix (callback service channel, queue, presence statuses). Settings that only exist in the Setup UI I walk you through.
- **Phase 2 - Callback:** I generate the Omni-Channel flow for your org, dry-run it, deploy it, and tell you how to link it to your phone number in Setup. **You place test calls** (reps online / offline, press 1, rep accepts) and I verify the records.
- **Phase 3 - Voicemail:** I add the recording steps, the summary prompt template and the summary flow. You test again (leave a message, hang up early, run past the time limit).
- **Phase 4 - Final test matrix and cleanup:** a short test table (T1-T8), results recorded, cleanup of test records and a handover summary.
At the end of each phase I summarize what exists and **you decide** whether to continue. Changes are small and reversible: dry-run first, backups of active flows, new flow versions instead of edits in place. A human has to place the test calls; I tell you exactly what to do and what to report.

**What you need:** a Salesforce org with Agentforce Contact Center / Native Voice and a provisioned phone number, a user with admin rights who can deploy metadata, the `sf` CLI authenticated to the org, and Python 3. Einstein Generative AI / Prompt Builder is needed for the voicemail summary; call recording and transcription must be on.

Builds, in four phases, a voice experience on Salesforce Voice (Native Telephony / Agentforce Contact Center):
**callers who cannot reach a rep can request a callback and leave a voice message that is recorded, transcribed, summarized and attached to the callback request.**

Sources: Help "Configure Callbacks for Salesforce Voice", Help "Capture Customer Voice Messages in an Omni-Channel Flow",
Feature Guide "Capture Voice Message" (R264), and the internal "SDO Call Back Setup Guide" (SE tips).
Worked example: the `afcc` org (values shown as "Example:" - never assume them in another org).

## How to run this skill (rules)
1. **Inspect before you change.** Use `sf ... --target-org <alias>`; confirm the org ID/username with the user first. Read-only audit first, report PASS / FAIL / UNKNOWN with evidence.
2. **Ask, don't guess.** Ask the user for any name (queue, flow, routing config, channel), any optional step, and any business rule (when to offer a callback, attempts, delay, preview vs auto-dial). Offer a recommended default and its reason. Use `AskUserQuestion`.
3. **Explain what and why** for every item (the checklists below include a "Why" column - say it in plain words).
4. **Small, reversible changes.** Dry-run deploys (`--dry-run`) before real deploys; never edit an active flow in place without keeping a backup copy; flows get a new version on each deploy.
5. **Phase gates.** At the end of each phase, summarize what exists and **offer the user a test before continuing** (Phase 2 callback test before Phase 3 voicemail). The user decides whether to proceed.
6. A human has to place test calls. Tell them exactly what to do and what to report back; then verify with queries (VoiceCall, VoiceCallRecording, ContactRequest timestamps).
7. Record anything new learned in `references/lessons.md`.
8. **Not in v1 (do not build; tell the user these are planned or out of scope):** scheduled callbacks and a separate preview/auto-dial flow (planned for v2); confirming / entering a different callback number (DTMF); personal voicemail boxes. Voicemail by email is out of scope: at the end of Phase 3 mention that the user can explore it afterwards with their own Claude session (background notes in `references/phase3-voicemail.md` section 3.6; never built or tested).

## Start here
0. Read `references/preflight.md`, collect the answers (AskUserQuestion), and run the audit:
   `python3 scripts/audit_org.py --org <alias> --user <builder username> --settings` (read-only).
1. Build `cfg.json` and render the flow with `scripts/render_callback_flow.py` (see Phase 2/3). Never copy `assets/examples/*` to another org as is: they contain afcc IDs.

## The checklist (track with the task list; one line per item)
Phase 1 - Prerequisites  (details: `references/phase1-prerequisites.md`)
- [ ] 1.1 Native Voice working (a real inbound call creates a `VoiceCall` with `VendorType=NativeVoice`)
- [ ] 1.2 Permission sets for admin/reps
- [ ] 1.3 Omni-Channel on; builder can use voice flow actions
- [ ] 1.4 Phone number provisioned + Voice channel (Communication Channels)
- [ ] 1.5 Service channel for Contact Requests (`Callback`)
- [ ] 1.6 Routing configuration (Most Available / Least Active, 100% capacity)
- [ ] 1.7 Callback queue (Contact Request supported, routing config, members)
- [ ] 1.8 Presence statuses include Phone + Callback channels
- [ ] 1.9 SE tips: Voice Call "On Create" flow, US numbers, Preview Callback explicit
- [ ] 1.10 (voicemail only) Call recording + transcription ON; Einstein Generative AI / Prompt Builder ON

Phase 2 - Callback  (details: `references/phase2-callback.md`)
- [ ] 2.1 Decide design choices with the user (trigger condition, offer vs automatic, attempts/delay/preview, names)
- [ ] 2.2 Build the Omni-Channel flow (`AFCC_Callback_Flow`)
- [ ] 2.3 Link the flow to the number (Setup > Communication Channels, UI)
- [ ] 2.4 Contact link on the VoiceCall (`Contact__c`) and Voice Call layout Related Record field
- [ ] 2.5 **TEST A/B/C (offer to the user before Phase 3)**

Phase 3 - Voicemail  (details: `references/phase3-voicemail.md`)
- [ ] 3.1 Add record-message steps into the callback branch
- [ ] 3.2 Voice message summary prompt template (active version)
- [ ] 3.3 Record-triggered summary flow on Contact Request
- [ ] 3.4 Reason picklist mapping and description layout
- [ ] 3.5 Voicemail by email is NOT built by this skill (decision). Tell the user it exists as a follow-up; background notes: `references/phase3-voicemail.md` section 3.6

Phase 4 - Final testing  (details: `references/phase4-testing.md`)
- [ ] 4.1 Test matrix run and results recorded
- [ ] 4.2 Cleanup (temporary diagnostics, test records, unused channels/flows) and handover notes

## Files in this skill
- `references/preflight.md` - what to ask the user / collect before starting, and the config keys.
- `references/phase1-prerequisites.md` ... `phase4-testing.md` - step detail, Why, verification queries, user choices.
- `scripts/audit_org.py` - read-only Phase 1 audit (PASS/FAIL/WARN/INFO).
- `scripts/render_callback_flow.py` - renders the callback (+ optional voicemail / contact link) Omni-Channel flow for the target org from a JSON config.
- `references/lessons.md` - hard-won gotchas (read before building any flow).
- `references/org-example.md` - the values used in the `afcc` example org.
- `assets/` - `queue.queue-meta.xml.template` and `serviceChannel.serviceChannel-meta.xml.template` (fill the `{{...}}` placeholders), the summary flow and the prompt template (set your own template name in the flow), and `assets/examples/` (afcc-specific flows, reference only).
