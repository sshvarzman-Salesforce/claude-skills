# afcc-callback-voicemail-setup v1.0

A Claude Code skill that guides you through setting up IVR callbacks and caller voicemail (transcript + AI summary) on Agentforce Contact Center Native Voice.

## Install
Copy this folder to `~/.claude/skills/` (personal) or `<project>/.claude/skills/`, then start Claude Code and say: "Set up callbacks and voicemail on my AFCC org". Requirements: `sf` CLI logged in to the target org, Python 3, admin rights.

## In v1
Callback offer in the IVR, Contact Request routed through a callback queue, voicemail recording, transcript, AI summary and reason, optional Contact greeting/link, test matrix T1-T8, read-only org audit.

## Not in v1 (planned for v2)
Scheduled callbacks, separate preview/auto-dial flow, confirm/enter a different callback number, voicemail by email.

Note: `assets/examples/` contains flows from the author's demo org (IDs are specific to it); the renderer swaps in your org's values. Test on a demo/sandbox org first.
