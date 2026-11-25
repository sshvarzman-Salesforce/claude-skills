#!/usr/bin/env python3
"""Read-only Phase 1 audit for the AFCC callback + voicemail skill.

usage: audit_org.py --org <alias> [--user <username>] [--settings]

Prints PASS / FAIL / WARN / INFO lines with the evidence. Never changes the org.
--settings also retrieves Settings metadata (slower, ~1-2 min) to check Omni-Channel, call recording,
transcription and Einstein Generative AI.
"""
import argparse, json, os, re, subprocess, sys, tempfile


def sf(args, parse=True):
    r = subprocess.run(['sf'] + args, capture_output=True, text=True)
    if not parse:
        return r
    try:
        return json.loads(r.stdout)
    except Exception:
        return {'status': 1, 'message': (r.stdout + r.stderr)[-400:]}


def q(org, soql, tooling=False):
    args = ['data', 'query', '-o', org, '-q', soql, '--json']
    if tooling:
        args.append('-t')
    d = sf(args)
    if d.get('status') != 0:
        return None, d.get('message', 'query failed')
    return d['result']['records'], None


def out(level, item, detail=''):
    print('%-5s %-46s %s' % (level, item, detail))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--org', required=True)
    ap.add_argument('--user')
    ap.add_argument('--settings', action='store_true')
    a = ap.parse_args()
    org = a.org

    d = sf(['org', 'display', '-o', org, '--json'])
    if d.get('status') != 0:
        sys.exit('cannot read org: ' + str(d.get('message')))
    r = d['result']
    user = a.user or r['username']
    out('INFO', 'org', '%s | %s | %s' % (r['id'], r['username'], r['instanceUrl']))
    recs, e = q(org, 'SELECT Name, OrganizationType, IsSandbox FROM Organization')
    if recs:
        out('INFO', 'org type', '%s, sandbox=%s' % (recs[0]['OrganizationType'], recs[0]['IsSandbox']))

    # 1.1 Native Voice working (evidence from a real call)
    recs, e = q(org, 'SELECT Name, VendorType, CallType, CallStatus, CreatedDate FROM VoiceCall ORDER BY CreatedDate DESC LIMIT 5')
    if recs is None:
        out('FAIL', '1.1 VoiceCall object', 'not queryable: %s' % e)
    elif not recs:
        out('WARN', '1.1 Native Voice evidence', 'no VoiceCall yet - place a test call after provisioning the number')
    else:
        nv = [x for x in recs if x.get('VendorType') == 'NativeVoice']
        out('PASS' if nv else 'WARN', '1.1 Native Voice evidence',
            '%d of last %d calls have VendorType=NativeVoice (latest: %s)' % (len(nv), len(recs), recs[0]['VendorType']))
    recs, e = q(org, "SELECT TotalLicenses, UsedLicenses, Status FROM PermissionSetLicense WHERE DeveloperName='NativeVoicePsl'")
    if recs:
        out('INFO', '1.1 NativeVoicePsl (not authoritative)', 'TotalLicenses=%s UsedLicenses=%s Status=%s' % (recs[0]['TotalLicenses'], recs[0]['UsedLicenses'], recs[0]['Status']))

    # 1.2 permission sets
    names = ['ContactCenterAdminNativeCCaaS', 'ContactCenterAgentNativeCCaaS', 'ContactCenterSupervisorNativeCCaaS']
    recs, e = q(org, "SELECT Name FROM PermissionSet WHERE Name IN ('%s')" % "','".join(names))
    have = {x['Name'] for x in (recs or [])}
    for n in names:
        out('PASS' if n in have else 'FAIL', '1.2 permission set exists', n)
    recs, e = q(org, "SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE Assignee.Username='%s' AND PermissionSet.Name IN ('%s')" % (user, "','".join(names)))
    mine = {x['PermissionSet']['Name'] for x in (recs or [])}
    out('PASS' if 'ContactCenterAdminNativeCCaaS' in mine else 'FAIL', '1.2 builder has Admin set', '%s: %s' % (user, sorted(mine)))

    # 1.5 service channels
    recs, e = q(org, 'SELECT DeveloperName, RelatedEntity FROM ServiceChannel')
    chans = recs or []
    cr = [x['DeveloperName'] for x in chans if x['RelatedEntity'] == 'ContactRequest']
    out('PASS' if cr else 'FAIL', '1.5 service channel for ContactRequest', ', '.join(cr) or 'none - create one (assets/serviceChannel template)')
    ph = [x['DeveloperName'] for x in chans if x['RelatedEntity'] == 'VoiceCall']
    out('PASS' if ph else 'FAIL', '1.4 voice service channel', ', '.join(ph) or 'none')

    # 1.6 routing configs
    recs, e = q(org, 'SELECT DeveloperName, RoutingModel, CapacityPercentage, CapacityWeight FROM QueueRoutingConfig')
    good = [x['DeveloperName'] for x in (recs or []) if x['RoutingModel'] in ('MostAvailable', 'LeastActive') and x.get('CapacityPercentage') == 100]
    out('PASS' if good else 'FAIL', '1.6 routing config (Most Avail/Least Active, 100%)', ', '.join(good[:6]) or 'none qualify')

    # 1.7 queues that accept ContactRequest
    recs, e = q(org, "SELECT Queue.DeveloperName, Queue.Name FROM QueueSobject WHERE SobjectType='ContactRequest'")
    qs = [(x['Queue']['DeveloperName'], x['Queue']['Name']) for x in (recs or [])]
    if qs:
        for dn, nm in qs:
            m, _ = q(org, "SELECT COUNT(Id) c FROM GroupMember WHERE Group.DeveloperName='%s'" % dn)
            cnt = m[0]['c'] if m else '?'
            out('PASS', '1.7 queue supports ContactRequest', '%s ("%s"), members: %s' % (dn, nm, cnt))
    else:
        out('FAIL', '1.7 queue supports ContactRequest', 'none - create/extend a queue')
    recs, e = q(org, "SELECT Queue.DeveloperName FROM QueueSobject WHERE SobjectType='VoiceCall'")
    out('INFO', '1.7 live-call queues (VoiceCall)', ', '.join(sorted({x['Queue']['DeveloperName'] for x in (recs or [])})) or 'none')

    # 1.9 SE tips
    recs, e = q(org, "SELECT ApiName, IsActive FROM FlowDefinitionView WHERE ApiName LIKE '%Voice_Call_On_Create%'")
    if recs:
        for x in recs:
            out('PASS' if not x['IsActive'] else 'WARN', '1.9 Voice Call On Create flow', '%s active=%s%s' % (
                x['ApiName'], x['IsActive'], '' if not x['IsActive'] else ' -> can leave outbound callbacks stuck "dialing"; disable or exclude outbound'))
    else:
        out('INFO', '1.9 Voice Call On Create flow', 'not present')
    recs, e = q(org, "SELECT ApiName, IsActive FROM FlowDefinitionView WHERE ProcessType='RoutingFlow'")
    act = [x['ApiName'] for x in (recs or []) if x['IsActive']]
    out('INFO', 'active Omni-Channel flows', ', '.join(act) or 'none')

    # contact-link field (SDO custom)
    f = sf(['sobject', 'describe', '-o', org, '-s', 'VoiceCall', '--json'])
    names = {x['name'] for x in f.get('result', {}).get('fields', [])}
    out('PASS' if 'Contact__c' in names else 'INFO', 'VoiceCall.Contact__c (SDO custom field)',
        'present' if 'Contact__c' in names else 'absent - ask the user where to store the matched contact, or use --contact greeting')
    out('INFO', 'VoiceCall.RelatedRecordId', 'present' if 'RelatedRecordId' in names else 'absent (keep free for the Contact Request / Case)')

    # 1.10 voicemail prerequisites
    try:
        tpl = sf(['api', 'request', 'rest', '/services/data/v68.0/einstein/prompt-templates?pageSize=200', '-o', org])
        types = {}
        for p in tpl.get('promptRecords', []):
            t = p['fields']['Type']['value']
            types.setdefault(t, []).append(p['fields']['DeveloperName']['value'])
        vm = types.get('native_voice__voiceMessageSummary', [])
        out('PASS' if vm else 'WARN', '1.10 voice message summary templates', ', '.join(vm) or 'none (Prompt Builder / Einstein may be off, or feature not available)')
    except Exception as ex:
        out('WARN', '1.10 prompt templates', str(ex))
    recs, e = q(org, 'SELECT Address FROM OrgWideEmailAddress')
    out('INFO', 'org-wide email addresses (voicemail by email only)', str(len(recs or [])))

    if a.settings:
        tmp = tempfile.mkdtemp()
        pk = os.path.join(tmp, 'package.xml')
        open(pk, 'w').write('<?xml version="1.0" encoding="UTF-8"?><Package xmlns="http://soap.sforce.com/2006/04/metadata"><types><members>ThunderbirdVoice</members><members>OmniChannel</members><members>EinsteinGpt</members><name>Settings</name></types><types><members>*</members><name>ServicePresenceStatus</name></types><version>68.0</version></Package>')
        sf(['project', 'retrieve', 'start', '-o', org, '-x', pk, '--target-metadata-dir', os.path.join(tmp, 'o'), '--unzip'], parse=False)
        root = os.path.join(tmp, 'o')
        text = {}
        for dp, _, fs in os.walk(root):
            for fn in fs:
                if fn.endswith('.settings') or fn.endswith('.servicePresenceStatus'):
                    text[fn] = open(os.path.join(dp, fn)).read()

        def flag(fn, tag):
            m = re.search(r'<%s>(true|false)</%s>' % (tag, tag), text.get(fn, ''))
            return m.group(1) if m else 'unknown'
        out('PASS' if flag('OmniChannel.settings', 'enableOmniChannel') == 'true' else 'FAIL', '1.3 Omni-Channel enabled', flag('OmniChannel.settings', 'enableOmniChannel'))
        for tag in ('enableCallRecording', 'enableCallTranscription'):
            v = flag('ThunderbirdVoice.settings', tag)
            out('PASS' if v == 'true' else 'WARN', '1.10 ' + tag, v + ' (needed for voicemail)')
        v = flag('EinsteinGpt.settings', 'enableEinsteinGptPlatform')
        out('PASS' if v == 'true' else 'WARN', '1.10 Einstein Generative AI platform', v + ' (needed for the AI summary)')
        for fn, body in sorted(text.items()):
            if fn.endswith('.servicePresenceStatus'):
                ch = re.findall(r'<channel>(.*?)</channel>', body)
                lab = re.search(r'<label>(.*?)</label>', body)
                has_phone = any(c in ('sfdc_phone',) for c in ch)
                has_cb = any(c in cr for c in ch)
                if has_phone or has_cb:
                    out('PASS' if (has_phone and has_cb) else 'WARN', '1.8 presence status ' + fn.split('.')[0],
                        '"%s" channels=%s %s' % (lab.group(1) if lab else '', ch, '' if (has_phone and has_cb) else '-> reps on this status miss ' + ('callbacks' if has_phone else 'voice calls')))
    else:
        out('INFO', '1.3/1.8/1.10 settings + presence', 're-run with --settings to retrieve Omni-Channel, recording, transcription, Einstein and presence statuses')


if __name__ == '__main__':
    main()
