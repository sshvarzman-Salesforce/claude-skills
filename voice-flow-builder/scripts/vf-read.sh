#!/usr/bin/env bash
# Usage: vf-read.sh <org-alias> list                      -> lists flow versions (fullName, id)
#        vf-read.sh <org-alias> <FlowDev#Version> [out]   -> writes parsed metadataJson (default ./flow.json)
# e.g.   vf-read.sh <your-org-alias> 'Thunderbird_Airlines_Voice_flow#9' flow.json
# Uses the sf CLI's bundled node + @salesforce/core because `sf` has no registry entry for VoiceWorkflowVersion.
set -euo pipefail
ORG="$1"; WHAT="$2"; OUT="${3:-flow.json}"
SFDIR=$(ls -d ~/.aisuite/tools/sf/*/sf 2>/dev/null | sort -V | tail -1)
[ -z "$SFDIR" ] && SFDIR=$(dirname "$(dirname "$(readlink -f "$(command -v sf)")")")
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/r.mjs" <<JS
import {Org} from '$SFDIR/node_modules/@salesforce/core/lib/index.js';
import fs from 'fs';
const conn = (await Org.create({aliasOrUsername: '$ORG'})).getConnection();
if ('$WHAT' === 'list') {
  (await conn.metadata.list([{type:'VoiceWorkflowVersion'}], '69.0')).forEach(x => console.log(x.fullName + '\t' + x.id));
} else {
  const r = await conn.metadata.read('VoiceWorkflowVersion', '$WHAT');
  fs.writeFileSync('$OUT', JSON.stringify(JSON.parse(r.metadataJson), null, 2));
  console.error('status=' + r.status + ' version=' + r.versionNumber + ' -> $OUT');
}
JS
"$SFDIR/bin/node" "$TMP/r.mjs"
