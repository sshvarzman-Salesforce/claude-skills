#!/usr/bin/env python3
"""Render the two flows of the in-queue callback experience from the templates in ../assets.

usage:  render_flows.py --config cfg.json --out-dir <project>/force-app/main/default/flows

Writes  <main_flow_api_name>.flow-meta.xml   (the flow the phone channel points at)
        <in_queue_flow_api_name>.flow-meta.xml  (run by Set In-Queue Experience while the caller waits)

cfg.json (look the Ids up first, see SKILL.md step 2):
  live_queue_id / live_queue_label            queue inbound voice calls are routed to              (required)
  callback_queue_id / callback_queue_label    queue for callback Contact Requests                  (required)
  phone_channel_id                            Id of the voice service channel (sfdc_phone)         (required)
  callback_channel_devname / _label           service channel whose entity is ContactRequest       (required)
  main_flow_api_name       default "Queued_Callback_IVR_InQueue"
  main_flow_label          default "Queued Callback IVR In Queue"
  in_queue_flow_api_name   default "InQueue_Callback_Experience"
  in_queue_flow_label      default "InQueue Callback Experience"
  voice_profile            default "Juniper"        language  default "en-US"
  attempts 3 (1-5)   delay_minutes 15 (0-10080)   preview true (rep clicks to dial; false = auto dial on accept)
  stamp_callback_type      default true  (ContactRequest.Callback_Type__c = "Queued Callback"; the restricted picklist needs that value)
  minimum_wait_seconds     default 10    (the Set In-Queue Experience "minimumWaitTime" input; exact meaning not confirmed)
  hold_music_mode          "placeholder" (default) or "media"
  hold_music_media         default "Hold Music"  (the Media Label in the Play Prompt picker; only used in media mode)
  hold_music_minutes       default 2
  status                   default "Draft"  ("Active" deploys active: the in-queue flow must be active BEFORE the main flow can use it)

hold_music_mode "media" writes the Play Prompt node exactly as Flow Builder saves it (Media, no language/voice, offset N minutes, timeout path ENABLED with the timeout connector to Increment Loop, so the loop continues after N minutes).
In one org the CLI could NOT deploy any flow with a Media node (the platform's own check failed on VoiceEngagementMediaUsage.IsDefault):
if you hit "Enter a valid media label" use "placeholder", deploy as Draft, then pick the media in Flow Builder (SKILL.md step 5).
"placeholder" always renders status Draft (the loop would otherwise spin without any music).
"""
import argparse, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, '..', 'assets')
STAMP = ('        <inputAssignments>\n            <field>Callback_Type__c</field>\n            <value>\n'
         '                <stringValue>Queued Callback</stringValue>\n            </value>\n        </inputAssignments>\n')


def esc(v):
    return str(v).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


def inp(name, val=None, kind='stringValue'):
    if val is None:
        return '        <inputParameters>\n            <name>%s</name>\n        </inputParameters>\n' % name
    return '        <inputParameters>\n            <name>%s</name>\n            <value>\n                <%s>%s</%s>\n            </value>\n        </inputParameters>\n' % (name, kind, val, kind)


def placeholder_node(language, voice):
    """Deployable stand-in for the hold music node: a spoken message (replace it with the Media node in Flow Builder)."""
    x = ('    <actionCalls>\n        <name>Play_Hold_Music</name>\n        <label>Play Hold Music</label>\n        <locationX>0</locationX>\n        <locationY>0</locationY>\n'
         '        <actionName>playPromptAsyncAction</actionName>\n        <actionType>playPromptAsyncAction</actionType>\n'
         '        <connector>\n            <targetReference>Increment_Loop</targetReference>\n        </connector>\n'
         '        <flowTransactionModel>CurrentTransaction</flowTransactionModel>\n')
    x += inp('promptType', 'Message') + inp('promptMessage', 'PLACEHOLDER - replace this node with Play Prompt, Prompt Type Media, Media Label = your hold music.')
    x += inp('mediaName') + inp('recordId', '{!recordId}') + inp('userResponseSettings', 'false', 'booleanValue') + inp('responseValues')
    x += inp('isResponseDelimiterEnabled', 'false', 'booleanValue') + inp('responseDelimiter') + inp('responseTime', '10.0', 'numberValue')
    x += inp('requireResponseRetry', 'false', 'booleanValue') + inp('retryCount', '2.0', 'numberValue') + inp('inputValueLength') + inp('maxInputValueLength') + inp('minInputValueLength')
    x += inp('languageValue', language) + inp('voiceProfileValue', voice) + inp('customizeRetryMessage')
    x += inp('interDigitResponseTimeout', '5.0', 'numberValue') + inp('customizeRetryMedia') + inp('isCustomizedRetryMessageSet', 'false', 'booleanValue')
    x += ('        <isWaitUntilCompleted>true</isWaitUntilCompleted>\n        <nameSegment>playPromptAsyncAction</nameSegment>\n'
          '        <offset>1</offset>\n        <offsetUnit>Minutes</offsetUnit>\n        <storeOutputAutomatically>true</storeOutputAutomatically>\n'
          '        <timeoutConnector>\n            <targetReference>Increment_Loop</targetReference>\n        </timeoutConnector>\n'
          '        <timeoutPathUsage>EnableTimeoutPath</timeoutPathUsage>\n    </actionCalls>\n')
    return x


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--config', required=True)
    ap.add_argument('--out-dir', required=True)
    a = ap.parse_args()
    c = json.load(open(a.config, encoding='utf-8-sig'))
    for k in ('live_queue_id', 'live_queue_label', 'callback_queue_id', 'callback_queue_label', 'phone_channel_id',
              'callback_channel_devname', 'callback_channel_label'):
        if not c.get(k):
            sys.exit('config missing: ' + k)
    attempts, delay = int(c.get('attempts', 3)), int(c.get('delay_minutes', 15))
    if not 1 <= attempts <= 5:
        sys.exit('attempts must be 1-5')
    if not 0 <= delay <= 10080:
        sys.exit('delay_minutes must be 0-10080')
    mode = c.get('hold_music_mode', 'placeholder')
    if mode not in ('placeholder', 'media'):
        sys.exit('hold_music_mode must be placeholder or media')
    status = c.get('status', 'Draft')
    if mode == 'placeholder':
        status = 'Draft'
    if status not in ('Draft', 'Active'):
        sys.exit('status must be Draft or Active')
    language, voice = c.get('language', 'en-US'), c.get('voice_profile', 'Juniper')
    main_api = c.get('main_flow_api_name', 'Queued_Callback_IVR_InQueue')
    iq_api = c.get('in_queue_flow_api_name', 'InQueue_Callback_Experience')
    vals = {
        'LIVE_QUEUE_ID': c['live_queue_id'], 'LIVE_QUEUE_LABEL': esc(c['live_queue_label']),
        'CALLBACK_QUEUE_ID': c['callback_queue_id'], 'CALLBACK_QUEUE_LABEL': esc(c['callback_queue_label']),
        'PHONE_CHANNEL_ID': c['phone_channel_id'],
        'CALLBACK_CHANNEL_DEVNAME': c['callback_channel_devname'], 'CALLBACK_CHANNEL_LABEL': esc(c['callback_channel_label']),
        'MAIN_FLOW_LABEL': esc(c.get('main_flow_label', 'Queued Callback IVR In Queue')),
        'IN_QUEUE_FLOW_LABEL': esc(c.get('in_queue_flow_label', 'InQueue Callback Experience')),
        'IN_QUEUE_FLOW_API_NAME': iq_api,
        'VOICE_PROFILE': voice, 'LANGUAGE': language,
        'ATTEMPTS': '%d.0' % attempts, 'DELAY': '%d.0' % delay,
        'PREVIEW': 'true' if c.get('preview', True) else 'false',
        'CALLBACK_TYPE_ASSIGNMENT': STAMP if c.get('stamp_callback_type', True) else '',
        'MINIMUM_WAIT_SECONDS': str(int(c.get('minimum_wait_seconds', 10))),
        'STATUS': status,
    }
    if mode == 'media':
        node = open(os.path.join(ASSETS, 'hold_music_node.xml.part'), encoding='utf-8').read()
        node = node.replace('{{HOLD_MUSIC_MEDIA}}', esc(c.get('hold_music_media', 'Hold Music'))).replace('{{HOLD_MINUTES}}', str(int(c.get('hold_music_minutes', 2))))
    else:
        node = placeholder_node(language, voice)
    os.makedirs(a.out_dir, exist_ok=True)
    for tpl, api in (('Main_IVR_With_InQueue', main_api), ('InQueue_Callback_Experience', iq_api)):
        s = open(os.path.join(ASSETS, tpl + '.flow-meta.xml.template'), encoding='utf-8').read()
        s = s.replace('{{HOLD_MUSIC_NODE}}', node)
        for k, v in vals.items():
            s = s.replace('{{%s}}' % k, v)
        left = re.findall(r'\{\{[A-Z_]+\}\}', s)
        if left:
            sys.exit('unreplaced placeholders in %s: %s' % (tpl, sorted(set(left))))
        out = os.path.join(a.out_dir, api + '.flow-meta.xml')
        open(out, 'w', encoding='utf-8', newline='\n').write(s)
        print('wrote', out, '(status %s)' % status)
    if mode == 'placeholder':
        print('NOTE: hold music node is a placeholder; both flows are Draft. See SKILL.md step 5 to set the Media node in Flow Builder.')


main()
