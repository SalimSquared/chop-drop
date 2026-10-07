#!/usr/bin/env python3
"""Remove unused native-purpose strings from the export shell, not game resources."""
import pathlib
import plistlib
import re

root=pathlib.Path('out/ios')
project=(root/'ChopDrop.xcodeproj/project.pbxproj').read_text()
# Godot4.7.2 retains Xcode build-setting placeholders in this source plist.
# Select the exact path referenced by the exported target, then validate the
# expanded bundle identity separately after Xcode builds the app.
plist_paths=set(re.findall(r'\bINFOPLIST_FILE\s*=\s*"([^";]+)"\s*;',project))
assert plist_paths=={'ChopDrop/ChopDrop-Info.plist'}, 'Unexpected target Info.plist reference'
assert re.search(r'\bPRODUCT_BUNDLE_IDENTIFIER\s*=\s*"?ng\.kasu\.chopdrop"?\s*;',project), 'Unexpected target bundle ID'
path=root/'ChopDrop/ChopDrop-Info.plist'
info=plistlib.loads(path.read_bytes())
assert info.get('CFBundleIdentifier') in ['$(PRODUCT_BUNDLE_IDENTIFIER)','ng.kasu.chopdrop'], 'Unexpected source plist bundle identity'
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
