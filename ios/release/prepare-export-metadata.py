#!/usr/bin/env python3
"""Remove unused native-purpose strings from the export shell, not game resources."""
import pathlib
import plistlib

candidates=[]
for path in pathlib.Path('out/ios').rglob('*Info.plist'):
    info=plistlib.loads(path.read_bytes())
    if info.get('CFBundleIdentifier')=='ng.kasu.chopdrop':
        candidates.append((path,info))
assert len(candidates)==1, 'Could not identify the main exported app Info.plist'
path,info=candidates[0]
unused=[
 'NSCameraUsageDescription','NSMicrophoneUsageDescription',
 'NSLocationWhenInUseUsageDescription','NSLocationAlwaysAndWhenInUseUsageDescription',
 'NSPhotoLibraryUsageDescription','NSPhotoLibraryAddUsageDescription',
 'NSUserTrackingUsageDescription'
]
for key in unused:
    info.pop(key,None)
path.write_bytes(plistlib.dumps(info))
print('Export-shell metadata retains no unused camera, microphone, location, photos or tracking purpose strings')
