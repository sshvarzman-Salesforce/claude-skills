#!/usr/bin/env python3
"""Render the Schedule Callback autolaunched flow from assets/force-app/main/default/flows/Schedule_Callback.flow-meta.xml.template.

usage:  render_flow.py --config cfg.json --out <project>/force-app/main/default/flows/Schedule_Callback.flow-meta.xml

cfg.json:
  scheduled_queue_id        18-char Id of the queue scheduled callbacks are routed to   SELECT Id FROM Group WHERE Type='Queue' AND Name='Scheduled Callbacks'
  scheduled_queue_label     its label
  callback_channel_devname  developer name of the service channel whose entity is ContactRequest
  callback_channel_label    its label
  attempts                  default 3   (1-5)
  delay_minutes             default 15  (0-10080)
  preview                   default true (rep clicks to dial; false = automatic dialing)
"""
import argparse, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, '..', 'assets', 'force-app', 'main', 'default', 'flows', 'Schedule_Callback.flow-meta.xml.template')


def esc(v):
    return str(v).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--config', required=True)
    ap.add_argument('--out', required=True)
    a = ap.parse_args()
    c = json.load(open(a.config))
    for k in ('scheduled_queue_id', 'scheduled_queue_label', 'callback_channel_devname', 'callback_channel_label'):
        if not c.get(k):
            sys.exit('config missing: ' + k)
    attempts = int(c.get('attempts', 3))
    delay = int(c.get('delay_minutes', 15))
    if not 1 <= attempts <= 5:
        sys.exit('attempts must be 1-5')
    if not 0 <= delay <= 10080:
        sys.exit('delay_minutes must be 0-10080')
    vals = {'SCHEDULED_QUEUE_ID': c['scheduled_queue_id'], 'SCHEDULED_QUEUE_LABEL': esc(c['scheduled_queue_label']),
            'CALLBACK_CHANNEL_DEVNAME': c['callback_channel_devname'], 'CALLBACK_CHANNEL_LABEL': esc(c['callback_channel_label']),
            'ATTEMPTS': '%d.0' % attempts, 'DELAY': '%d.0' % delay, 'PREVIEW': 'true' if c.get('preview', True) else 'false'}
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
