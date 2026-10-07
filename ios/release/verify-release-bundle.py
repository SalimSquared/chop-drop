#!/usr/bin/env python3
"""Release gates against the user-approved runtime and expected app identity."""
import hashlib
import json
import pathlib
import plistlib
import sys

def normalized_files(path):
    return sorted((f['path'], int(f['size']), f['sha256'])
                  for f in json.loads(pathlib.Path(path).read_text())['files'])

if sys.argv[1] == 'pack':
    actual, approved = map(normalized_files, sys.argv[2:4])
    assert len(actual) == 282 and actual == approved, 'Shipping payload differs from approved iPhone build'
    assert not any('qa/capture_ios_ui' in p for p, _, _ in actual), 'QA fixture in shipping pack'
    print('All 282 shipping payloads match approved game byte-for-byte')
elif sys.argv[1] == 'bundle':
    app, pack = map(pathlib.Path, sys.argv[2:4])
    info = plistlib.loads((app / 'Info.plist').read_bytes())
    assert info['CFBundleIdentifier'] == 'ng.kasu.chopdrop'
    assert info['CFBundleShortVersionString'] == '1.0.0' and info['CFBundleVersion'] == '1'
    assert info['UIDeviceFamily'] == [1], 'Expected iPhone-only release'
    assert info.get('UILaunchStoryboardName') or 'UILaunchScreen' in info, 'Missing launch screen'
    assert hashlib.sha256((app/'ChopDrop.pck').read_bytes()).digest() == hashlib.sha256(pack.read_bytes()).digest()
    privacy = list(app.rglob('PrivacyInfo.xcprivacy'))
    assert privacy, 'Missing privacy manifest'
    for path in privacy:
        p = plistlib.loads(path.read_bytes())
        assert not p.get('NSPrivacyTracking'), 'Unexpected tracking'
        assert not p.get('NSPrivacyTrackingDomains'), 'Unexpected tracking domains'
        assert not p.get('NSPrivacyCollectedDataTypes'), 'Unexpected data collection'
    assert not any(k in info for k in ['NSCameraUsageDescription','NSMicrophoneUsageDescription','NSLocationWhenInUseUsageDescription']), 'Unexpected native permission'
    receipt = {
        'approved_game_commit':'6427f60a1e122805aa895f272d30258704d6cd17',
        'bundle_id':info['CFBundleIdentifier'],'version':'1.0.0','build':'1',
        'device_family':info['UIDeviceFamily'],'minimum_ios':info.get('MinimumOSVersion'),
        'shipping_pack_sha256':hashlib.sha256(pack.read_bytes()).hexdigest(),
        'privacy_manifests':[str(p.relative_to(app)) for p in privacy],
        'qa_fixture_excluded':True,
        'scope':'Device archive audit, not physical-device gameplay QA'
    }
    pathlib.Path('out/evidence/RELEASE_BUNDLE_RECEIPT.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print('Device archive identity, shipping pack, launch screen and privacy verified')
else:
    raise SystemExit('Unknown verification stage')
