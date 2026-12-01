#!/usr/bin/env python3
"""Render the Queued Callback IVR Omni-Channel flow from the template in ../assets.

usage:  render_flow.py --config cfg.json --out <project>/force-app/main/default/flows/Queued_Callback_IVR.flow-meta.xml

cfg.json (look the Ids up first, see SKILL.md step 2):
  live_queue_id            18-char Id of the queue inbound voice calls go to     SELECT Id FROM Group WHERE Type='Queue' AND Name='General Voice'
  live_queue_label         its label                                              "General Voice"
  callback_queue_id        18-char Id of the queue for callback Contact Requests
  callback_queue_label     its label
  phone_channel_id         Id of the voice service channel                        SELECT Id FROM ServiceChannel WHERE DeveloperName='sfdc_phone'
  callback_channel_devname developer name of the service channel whose entity is ContactRequest
  callback_channel_label   its label
  flow_label               default "Queued Callback IVR"   (the API name comes from the output file name)
  voice_profile            default "Juniper"
  language                 default "en-US"
  attempts                 default 3   (1-5)
  delay_minutes            default 15  (0-10080)
  preview                  default true  (rep clicks to dial; false = the system dials automatically when the rep accepts)
  stamp_callback_type      default false (true = set ContactRequest.Callback_Type__c = "Queued Callback"; the picklist field must exist)
"""
import argparse, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, '..', 'assets', 'Queued_Callback_IVR.flow-meta.xml.template')
STAMP = ('        <inputAssignments>\n            <field>Callback_Type__c</field>\n            <value>\n'
         '                <stringValue>Queued Callback</stringValue>\n            </value>\n        </inputAssignments>\n')


def esc(v):
    return str(v).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--config', required=True)
    ap.add_argument('--out', required=True)
    a = ap.parse_args()
    c = json.load(open(a.config))
    for k in ('live_queue_id', 'live_queue_label', 'callback_queue_id', 'callback_queue_label', 'phone_channel_id',
              'callback_channel_devname', 'callback_channel_label'):
        if not c.get(k):
            sys.exit('config missing: ' + k)
    attempts = int(c.get('attempts', 3))
    delay = int(c.get('delay_minutes', 15))
    if not 1 <= attempts <= 5:
        sys.exit('attempts must be 1-5')
    if not 0 <= delay <= 10080:
        sys.exit('delay_minutes must be 0-10080')
    vals = {
        'LIVE_QUEUE_ID': c['live_queue_id'], 'LIVE_QUEUE_LABEL': esc(c['live_queue_label']),
        'CALLBACK_QUEUE_ID': c['callback_queue_id'], 'CALLBACK_QUEUE_LABEL': esc(c['callback_queue_label']),
        'PHONE_CHANNEL_ID': c['phone_channel_id'],
        'CALLBACK_CHANNEL_DEVNAME': c['callback_channel_devname'], 'CALLBACK_CHANNEL_LABEL': esc(c['callback_channel_label']),
        'FLOW_LABEL': esc(c.get('flow_label', 'Queued Callback IVR')),
        'VOICE_PROFILE': c.get('voice_profile', 'Juniper'), 'LANGUAGE': c.get('language', 'en-US'),
        'ATTEMPTS': '%d.0' % attempts, 'DELAY': '%d.0' % delay,
        'PREVIEW': 'true' if c.get('preview', True) else 'false',
        'CALLBACK_TYPE_ASSIGNMENT': STAMP if c.get('stamp_callback_type', False) else '',
    }
    s = open(TEMPLATE, encoding='utf-8').read()
    for k, v in vals.items():
        s = s.replace('{{%s}}' % k, v)
    left = re.findall(r'\{\{[A-Z_]+\}\}', s)
    if left:
        sys.exit('unreplaced placeholders: %s' % sorted(set(left)))
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    open(a.out, 'w', encoding='utf-8', newline='\n').write(s)
    print('wrote', a.out)


main()
