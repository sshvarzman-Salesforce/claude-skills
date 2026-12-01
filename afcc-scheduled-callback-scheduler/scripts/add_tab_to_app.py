#!/usr/bin/env python3
"""Add the Callback_Scheduler tab (and its console workspace mapping) to a retrieved Lightning console app file.

usage:  add_tab_to_app.py <path to Some_App.app-meta.xml> [--tab Callback_Scheduler]

Retrieve the app first   sf project retrieve start -o <alias> -m CustomApplication:<AppDeveloperName>
then run this, then deploy only that app file.  Idempotent: running it twice changes nothing.
Why a script: an app file is long and must keep every other tab, so we only insert two small blocks:
  <tabs>Callback_Scheduler</tabs>                         after the last existing <tabs> line
  <mappings><tab>Callback_Scheduler</tab></mappings>      after the last existing workspace mapping (so the tab opens as a console workspace tab)
"""
import argparse, re, sys


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('app')
    ap.add_argument('--tab', default='Callback_Scheduler')
    a = ap.parse_args()
    s = open(a.app, encoding='utf-8').read()
    eol = '\r\n' if '\r\n' in s else '\n'
    s = s.replace('\r\n', '\n')
    if '<navType>Console</navType>' not in s:
        sys.exit('this is not a Console navigation app (navType is not Console); add the tab by hand')
    changed = False
    if '<tabs>%s</tabs>' % a.tab not in s:
        last = list(re.finditer(r'    <tabs>[^<]+</tabs>\n', s))[-1]
        s = s[:last.end()] + '    <tabs>%s</tabs>\n' % a.tab + s[last.end():]
        changed = True
    block = '        <mappings>\n            <tab>%s</tab>\n        </mappings>\n' % a.tab
    if block not in s:
        ms = list(re.finditer(r'        <mappings>\n            <tab>[^<]+</tab>\n        </mappings>\n', s))
        if ms:
            s = s[:ms[-1].end()] + block + s[ms[-1].end():]
            changed = True
        else:
            print('no workspace mappings in this app; the tab is added to the nav only')
    open(a.app, 'w', encoding='utf-8', newline='').write(s.replace('\n', eol))
    print('updated' if changed else 'already there')


main()
