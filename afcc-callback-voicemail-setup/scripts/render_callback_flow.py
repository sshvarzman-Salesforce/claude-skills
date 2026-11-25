#!/usr/bin/env python3
"""Render the AFCC callback (+ optional voicemail) Omni-Channel flow for a new org.

Takes the proven afcc flow (assets/examples/AFCC_Callback_Flow.afcc-example.flow-meta.xml), swaps the org-specific
values for the ones in a JSON config, and removes the optional features you did not choose.

usage:
  render_callback_flow.py --config cfg.json --out force-app/main/default/flows/<ApiName>.flow-meta.xml
                          [--voicemail on|off] [--contact none|greeting|link] [--status Active|Draft]

cfg.json keys (all required unless a default is shown):
  flow_label                 "AFCC Callback Flow"
  live_queue_id              18-char Id of the queue that live calls are routed to (reps online / caller waits)
  live_queue_label           "General Voice"
  callback_queue_id          18-char Id of the callback queue
  callback_queue_label       "Callbacks"
  phone_channel_id           Id of the voice ServiceChannel (sfdc_phone)  -> SELECT Id FROM ServiceChannel WHERE DeveloperName='sfdc_phone'
  callback_channel_devname   "Callback"  (developer name of the ServiceChannel whose related entity is ContactRequest)
  callback_channel_label     defaults to callback_channel_devname
  voice_profile              "Juniper"   (Play Prompt voice)
  language                   "en-US"
  max_recording_seconds      30
  callback_attempts          3           (1-5)
  callback_delay_minutes     15          (max 10080)
  preview_callback           true
  contact_link_field         "Contact__c"  (only for --contact link; SDO custom field on VoiceCall. Ask the user where a
                                            standard org should store the contact; do NOT use RelatedRecordId for a Contact)

Modes:
  --voicemail on   callback branch records a message (needs call recording + transcription ON; see phase 3)
  --voicemail off  callback only (Phase 2)
  --contact none     no contact lookup, generic greeting
  --contact greeting match a Contact by phone for a personalized greeting only
  --contact link     greeting + store the matched contact on the VoiceCall (contact_link_field)
"""
import argparse, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, '..', 'assets', 'examples', 'AFCC_Callback_Flow.afcc-example.flow-meta.xml')

# literal values in the afcc example that are replaced
AFCC = dict(
    live_queue_id='00GgK00000EQQxWUAX',
    callback_queue_id='00GgK00000ESmrFUAT',
    phone_channel_id='0N9gK000003rIjTSAU',
)


def must_replace(s, old, new, expect_min=1):
    n = s.count(old)
    if n < expect_min:
        raise SystemExit('template drift: %r not found (expected >= %d)' % (old, expect_min))
    return s.replace(old, new)


def remove_block(s, tag, name):
    pat = re.compile(r'    <%s>\n(?:(?!    </%s>).)*?<name>%s</name>.*?    </%s>\n' % (tag, tag, re.escape(name), tag), re.S)
    m = None
    for mm in re.finditer(r'    <%s>.*?\n    </%s>\n' % (tag, tag), s, flags=re.S):
        if '        <name>%s</name>' % name in mm.group(0):
            m = mm
            break
    if not m:
        raise SystemExit('template drift: element %s/%s not found' % (tag, name))
    return s.replace(m.group(0), '', 1)


def retarget(s, old, new):
    return must_replace(s, '<targetReference>%s</targetReference>' % old, '<targetReference>%s</targetReference>' % new)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--config', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--voicemail', choices=['on', 'off'], default='on')
    ap.add_argument('--contact', choices=['none', 'greeting', 'link'], default='greeting')
    ap.add_argument('--status', choices=['Active', 'Draft'], default='Active')
    a = ap.parse_args()

    c = json.load(open(a.config))
    c.setdefault('callback_channel_label', c.get('callback_channel_devname', 'Callback'))
    c.setdefault('voice_profile', 'Juniper')
    c.setdefault('language', 'en-US')
    c.setdefault('max_recording_seconds', 30)
    c.setdefault('callback_attempts', 3)
    c.setdefault('callback_delay_minutes', 15)
    c.setdefault('preview_callback', True)
    c.setdefault('contact_link_field', 'Contact__c')
    for k in ('flow_label', 'live_queue_id', 'live_queue_label', 'callback_queue_id', 'callback_queue_label',
              'phone_channel_id', 'callback_channel_devname'):
        if not c.get(k):
            raise SystemExit('config missing: ' + k)
    if not 1 <= int(c['callback_attempts']) <= 5:
        raise SystemExit('callback_attempts must be 1-5')
    if not 0 <= int(c['callback_delay_minutes']) <= 10080:
        raise SystemExit('callback_delay_minutes must be 0-10080')

    s = open(TEMPLATE).read()

    # ---- optional features
    if a.voicemail == 'off':
        s = retarget(s, 'Leave_Message_Prompt', 'Set_Callback_Number')
        s = retarget(s, 'Get_Call_Status', 'Callback_Confirmation')
        for tag, name in (('actionCalls', 'Leave_Message_Prompt'), ('actionCalls', 'Capture_Voice_Message_Action_1'),
                          ('recordLookups', 'Get_Call_Status'), ('decisions', 'Call_Still_Connected')):
            s = remove_block(s, tag, name)
    if a.contact in ('none', 'greeting'):
        s = remove_block(s, 'decisions', 'Contact_Found')
        s = remove_block(s, 'recordUpdates', 'Link_Contact_to_Voice_Call')
    if a.contact == 'greeting':
        s = retarget(s, 'Contact_Found', 'Welcome')
    if a.contact == 'none':
        s = remove_block(s, 'recordLookups', 'Get_Contact')
        s = retarget(s, 'Get_Contact', 'Welcome')

    # ---- org values
    s = must_replace(s, AFCC['live_queue_id'], c['live_queue_id'])
    s = must_replace(s, AFCC['callback_queue_id'], c['callback_queue_id'])
    s = must_replace(s, AFCC['phone_channel_id'], c['phone_channel_id'])
    s = must_replace(s, '<stringValue>General Voice</stringValue>', '<stringValue>%s</stringValue>' % c['live_queue_label'])
    s = must_replace(s, '<stringValue>Callbacks</stringValue>', '<stringValue>%s</stringValue>' % c['callback_queue_label'])
    s = must_replace(s, '<name>serviceChannelLabel</name>\n            <value>\n                <stringValue>Callback</stringValue>',
                     '<name>serviceChannelLabel</name>\n            <value>\n                <stringValue>%s</stringValue>' % c['callback_channel_label'])
    s = must_replace(s, '<name>serviceChannelDevName</name>\n            <value>\n                <stringValue>Callback</stringValue>',
                     '<name>serviceChannelDevName</name>\n            <value>\n                <stringValue>%s</stringValue>' % c['callback_channel_devname'])
    s = must_replace(s, '<setupReference>Callback</setupReference>', '<setupReference>%s</setupReference>' % c['callback_channel_devname'])
    s = s.replace('<stringValue>Juniper</stringValue>', '<stringValue>%s</stringValue>' % c['voice_profile'])
    s = s.replace('<stringValue>en-US</stringValue>', '<stringValue>%s</stringValue>' % c['language'])
    if a.voicemail == 'on':
        s = must_replace(s, '<name>maxVoiceMessageDuration</name>\n            <value>\n                <stringValue>30</stringValue>',
                         '<name>maxVoiceMessageDuration</name>\n            <value>\n                <stringValue>%d</stringValue>' % int(c['max_recording_seconds']))
    s = must_replace(s, '<field>AvailableCallbackAttempts</field>\n            <value>\n                <numberValue>3.0</numberValue>',
                     '<field>AvailableCallbackAttempts</field>\n            <value>\n                <numberValue>%d.0</numberValue>' % int(c['callback_attempts']))
    s = must_replace(s, '<field>DelayBetweenCallbackAttempts</field>\n            <value>\n                <numberValue>15.0</numberValue>',
                     '<field>DelayBetweenCallbackAttempts</field>\n            <value>\n                <numberValue>%d.0</numberValue>' % int(c['callback_delay_minutes']))
    s = must_replace(s, '<field>IsPreviewCallback</field>\n            <value>\n                <booleanValue>true</booleanValue>',
                     '<field>IsPreviewCallback</field>\n            <value>\n                <booleanValue>%s</booleanValue>' % ('true' if c['preview_callback'] else 'false'))
    if a.contact == 'link':
        s = must_replace(s, '<field>Contact__c</field>', '<field>%s</field>' % c['contact_link_field'])
        s = s.replace('Contact__c is the field', '%s is the field' % c['contact_link_field'])
    s = must_replace(s, '<interviewLabel>AFCC Callback Flow ', '<interviewLabel>%s ' % c['flow_label'])
    s = must_replace(s, '<label>AFCC Callback Flow</label>', '<label>%s</label>' % c['flow_label'])
    s = re.sub(r'<status>(Active|Draft)</status>', '<status>%s</status>' % a.status, s, count=1)

    # leftovers that would betray a half-substituted file
    for key, lit in AFCC.items():
        if c[key] != lit:
            assert lit not in s, 'afcc literal still present: ' + lit
    open(a.out, 'w').write(s)
    print('wrote %s (voicemail=%s, contact=%s, status=%s)' % (a.out, a.voicemail, a.contact, a.status))


if __name__ == '__main__':
    main()
