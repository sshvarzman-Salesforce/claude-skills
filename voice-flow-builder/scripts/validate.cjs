#!/usr/bin/env node
// Static validator for Voice Flow Builder JSON (metadataJson of VoiceWorkflowVersion).
// Usage: node validate.cjs flow.json   (exit 1 if any ERR)
const fs = require('fs');
const f = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const errs = [], warns = [];
const E = (m) => errs.push(m), W = (m) => warns.push(m);
const nodes = f.nodes || [], byName = Object.fromEntries(nodes.map(n => [n.apiName, n]));
const res = new Set((f.resources || []).map(r => r.name));
const resType = Object.fromEntries((f.resources || []).map(r => [r.name, r.dataType]));
const TYPES = ['play_prompt','get_caller_intent','collect_single_slot','crm_action','terminal'];
const STD_TOOLS = ['getRecords','createRecord','updateRecord'];

// uniqueness / entry
const seen = new Set();
nodes.forEach(n => { if (seen.has(n.apiName)) E(`duplicate apiName ${n.apiName}`); seen.add(n.apiName); });
if (!byName[f.entryNode]) E(`entryNode "${f.entryNode}" not found`);
const starts = nodes.filter(n => n.isStartNode);
if (starts.length !== 1) E(`expected exactly 1 isStartNode, found ${starts.length}`);
else if (starts[0].apiName !== f.entryNode) E(`isStartNode (${starts[0].apiName}) != entryNode (${f.entryNode})`);
['config','resources','nodes'].forEach(k => { if (!f[k]) E(`missing top-level "${k}"`); });

// refs {resource.x} used in any string
const refs = (s) => [...String(s).matchAll(/\{resource\.([A-Za-z0-9_]+)\}/g)].map(m => m[1]);
const walk = (o, cb) => { if (typeof o === 'string') cb(o); else if (o && typeof o === 'object') Object.values(o).forEach(v => walk(v, cb)); };

const globalIntents = new Set((f.globalIntents || []).map(g => g.name));
(f.globalTransitions || []).forEach(t => {
  if (!byName[t.target]) E(`globalTransition → missing node ${t.target}`);
  if (!globalIntents.has(t.intent)) E(`globalTransition intent "${t.intent}" not in globalIntents`);
});

for (const n of nodes) {
  const id = n.apiName;
  if (!TYPES.includes(n.type)) E(`${id}: unknown type ${n.type}`);
  if (n.nodeTimeoutSec == null) W(`${id}: no nodeTimeoutSec`);
  walk(n, s => refs(s).forEach(r => { if (!res.has(r)) E(`${id}: {resource.${r}} not declared in resources`); }));
  const tr = n.transitions || [];
  tr.forEach(t => { if (!byName[t.target]) E(`${id}: transition → missing node ${t.target}`); });

  if (n.type === 'terminal') {
    if (tr.length) E(`${id}: terminal must not have transitions`);
    if (!n.flowIntent) W(`${id}: terminal has no flowIntent`);
    if (n.description) { try { const j = JSON.parse(n.description);
      Object.keys(j.outputs || {}).forEach(k => { if (!(f.outputs || []).some(o => o.name === k)) W(`${id}: exit output "${k}" not declared in flow outputs`); });
    } catch { W(`${id}: terminal description is not JSON (exit/outputs convention)`); } }
    continue;
  }
  if (!tr.length && n.type !== 'terminal') E(`${id}: ${n.type} has no transitions (dead end)`);
  if (['play_prompt','get_caller_intent','collect_single_slot'].includes(n.type) && n.type !== 'crm_action') {
    if (n.type === 'play_prompt' && !(n.prompt && n.prompt.text)) E(`${id}: play_prompt has empty prompt`);
  }
  if (n.type === 'play_prompt' && /PLACEHOLDER/i.test(n.description || '')) W(`${id}: PLACEHOLDER play_prompt (no real action behind it)`);

  if (n.type === 'get_caller_intent' || n.type === 'collect_single_slot') {
    if (!(n.prompt && n.prompt.text)) E(`${id}: empty prompt`);
    const hasSlots = (n.slots || []).length > 0, hasIntents = (n.intents || []).length > 0;
    if (n.type === 'get_caller_intent' && !hasSlots && !hasIntents) E(`${id}: get_caller_intent needs intents or slots`);
    if (hasSlots && hasIntents) W(`${id}: both intents and slots (unusual)`);
    if (n.type === 'collect_single_slot' && (n.slots || []).length !== 1) E(`${id}: collect_single_slot needs exactly 1 slot`);
    if (!n.speechEnabled && !n.dtmfEnabled) E(`${id}: neither speech nor dtmf enabled`);
    const iNames = new Set((n.intents || []).map(i => i.name));
    const keys = (n.intents || []).map(i => i.dtmfKey).filter(Boolean);
    if (new Set(keys).size !== keys.length) E(`${id}: duplicate dtmfKey among intents`);
    (n.intents || []).forEach(i => { if (!(i.phrases || []).length) W(`${id}: intent ${i.name} has no phrases`);
      if (!tr.some(t => t.type === 'intent' && t.intent === i.name) && !globalIntents.has(i.name)) E(`${id}: intent "${i.name}" has no transition`); });
    tr.filter(t => t.type === 'intent').forEach(t => { if (!iNames.has(t.intent)) E(`${id}: transition for undeclared intent "${t.intent}"`); });
    const ev = new Set(tr.filter(t => t.type === 'system_event').map(t => t.event));
    if (hasSlots && !ev.has('success')) E(`${id}: slot node needs a system_event success transition`);
    if (!n.retryResponse) W(`${id}: no retryResponse`);
    else {
      const rr = n.retryResponse;
      if (rr.maxRetries && !ev.has('onMaxRetries') && !ev.has('fallback')) W(`${id}: retries configured but no onMaxRetries/fallback transition`);
      (rr.retries || []).forEach(r => { if (hasSlots && n.type === 'get_caller_intent' && r.condition === 'not_recognized') E(`${id}: get_caller_intent slot node retry condition must be "confirmation_rejected", not "not_recognized" (runtime rejects whole flow: "Invalid voice flow configuration")`); });
      if ((rr.retries || []).some(r => r.action === 'reprompt_sequence') && !(rr.rePrompts || []).length) E(`${id}: reprompt_sequence with no rePrompts`);
    }
    (n.slots || []).forEach(s => {
      if (!res.has(s.variable)) E(`${id}: slot variable "${s.variable}" not in resources`);
      else if (resType[s.variable] !== s.type) E(`${id}: slot ${s.variable} type ${s.type} != resource type ${resType[s.variable]}`);
      if (s.required && !(s.prompt && s.prompt.text) && n.type === 'get_caller_intent') E(`${id}: required slot ${s.variable} has empty prompt`);
      if (s.required && !(s.prompt && s.prompt.text) && n.type === 'collect_single_slot') W(`${id}: required slot ${s.variable} has empty prompt (falls back to node prompt on first ask)`);
    });
    if (hasSlots && !n.speechEnabled && n.dtmfEnabled && (n.slots||[]).some(s => s.type === 'Text')) W(`${id}: Text slot with speech disabled cannot be captured`);
    if (n.dtmfEnabled && n.type === 'collect_single_slot' && !n.dtmfConfig) W(`${id}: dtmfEnabled but no dtmfConfig (no length/digit limits)`);
    if ((n.defaultLanguage == null) !== (n.ttsVoice == null)) E(`${id}: defaultLanguage and ttsVoice overrides must be paired`);
  }

  if (n.type === 'crm_action') {
    if (!(n.tools || []).length) E(`${id}: crm_action without tools`);
    if (!tr.some(t => t.event === 'success')) E(`${id}: crm_action needs a success transition`);
    (n.tools || []).forEach(t => {
      if (!STD_TOOLS.includes(t.name) && !(t.actionType === 'custom' && t.customActionType === 'apex'))
        E(`${id}: tool ${t.name} is not standard; Apex tools need actionType:"custom", customActionType:"apex" (else runtime: "Invalid Action Type")`);
      walk(t.inputMap, s => { const m = s.match(/^resource\.([A-Za-z0-9_]+)$/); if (m && !res.has(m[1])) E(`${id}: inputMap resource.${m[1]} not declared`); });
      Object.keys(t.outputMap || {}).forEach(k => { const m = k.match(/^resource\.(.+)$/); if (!m) E(`${id}: outputMap key "${k}" must start with resource.`); else if (!res.has(m[1])) E(`${id}: outputMap target ${k} not declared`); });
    });
    if (!n.fillerPrompt) W(`${id}: no fillerPrompt (silence while the action runs)`);
  }
}
// reachability
const reach = new Set(); const q = [f.entryNode];
const gt = (f.globalTransitions || []).map(t => t.target);
while (q.length) { const x = q.pop(); if (reach.has(x) || !byName[x]) continue; reach.add(x);
  (byName[x].transitions || []).forEach(t => q.push(t.target)); gt.forEach(t => q.push(t)); }
nodes.forEach(n => { if (!reach.has(n.apiName)) W(`${n.apiName}: unreachable`); });
// config
const c = f.config || {};
['defaultLanguage','ttsVoice','sttProvider','ttsProvider'].forEach(k => { if (!c[k]) W(`config.${k} missing`); });
if (!(f.outputs||[]).length) W('flow outputs empty — terminals cannot hand data to the caller of the flow');

console.log(`${nodes.length} nodes, ${reach.size} reachable`);
warns.forEach(w => console.log('WARN', w)); errs.forEach(e => console.log('ERR ', e));
console.log(`${errs.length} errors, ${warns.length} warnings`);
process.exit(errs.length ? 1 : 0);
