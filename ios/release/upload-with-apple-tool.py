#!/usr/bin/env python3
"""Keep Apple authentication output private; retain bounded public upload status."""
import json
import os
import pathlib
import re
import subprocess
import sys

root = pathlib.Path(os.environ['RUNNER_TEMP']) / ('chop-drop-signing-' + os.environ['GITHUB_RUN_ID'])
receipt = {'scope':'Apple tool acceptance; processing and TestFlight availability are verified separately'}

def public_message(value):
    text = str(value)
    text = re.sub(r'-----BEGIN.*?-----END[^\n]*-----', '[redacted key]', text, flags=re.S)
    text = re.sub(r'(?i)(?:authorization|bearer)[^\n]*', '[redacted authentication]', text)
    text = re.sub(r'[A-Za-z0-9_+/=-]{50,}', '[redacted token]', text)
    text = re.sub(r'[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}', '[redacted token]', text)
    return text[:400]

for stage, action in [('validation','--validate-app'),('upload','--upload-app')]:
    result = subprocess.run([
        'xcrun','altool',action,'--type','ios','--file',sys.argv[1],
        '--apiKey','XBC758WSF2','--apiIssuer','5bf1f4f5-9ba3-47e0-bec2-3f0ab006ec70',
        '--output-format','json'],capture_output=True,text=True)
    (root/('apple-'+stage+'.json')).write_text(result.stdout)
    (root/('apple-'+stage+'.stderr')).write_text(result.stderr)
    receipt[stage+'_exit_code'] = result.returncode
    try:
        data = json.loads(result.stdout)
        if isinstance(data,dict):
            if isinstance(data.get('RequestUUID'),str): receipt[stage+'_request_uuid'] = data['RequestUUID']
            for field in ['product-errors','product-warnings']:
                items = data.get(field,[])
                if isinstance(items,list):
                    receipt[stage+'_'+field] = [
                        {'code':item.get('code'),'message':public_message(item.get('message',''))}
                        for item in items[:10] if isinstance(item,dict)
                    ]
    except ValueError:
        receipt[stage+'_status_message'] = public_message(result.stderr)
    pathlib.Path('out/evidence/APPLE_UPLOAD_RECEIPT.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print(stage + ' returned ' + str(result.returncode))
    if result.returncode:
        raise SystemExit(result.returncode)
