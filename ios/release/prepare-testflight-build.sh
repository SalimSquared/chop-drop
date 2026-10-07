#!/usr/bin/env bash
# Build the exact approved game source. Dispatch only after live included-minute verification.
set -euo pipefail
ROOT="$PWD"
RELEASE_CI="$(cd "$(dirname "$0")" && pwd)"
test "$(git rev-parse HEAD)" = 6427f60a1e122805aa895f272d30258704d6cd17
TOOLS="$RUNNER_TEMP/chop-drop-tools"
mkdir -p "$TOOLS/blank" out/evidence out/ios
exec > >(tee out/evidence/build.log) 2>&1
test "$(uname -s)" = Darwin
xcodebuild -version
xcodebuild -showsdks
sw_vers
uname -m
python3 - <<'PY'
import hashlib,json,pathlib,zipfile
p=pathlib.Path('Chop-Drop-Current-Source-Recovery-20261006.zip')
assert hashlib.sha256(p.read_bytes()).hexdigest()=='b2c6001ed7a1d486778501bcc3b20711b0322c76e1abfc666680ea945a1965b6'
with zipfile.ZipFile(p) as z:
 assert all(not n.startswith('/') and '..' not in pathlib.PurePosixPath(n).parts for n in z.namelist())
 z.extractall('out/recovered')
root=pathlib.Path('out/recovered')
for name,digest in json.loads((root/'proof/RECOVERY_MANIFEST.json').read_text()).items():
 assert hashlib.sha256((root/name).read_bytes()).hexdigest()==digest,name
print('Recovered archive and all 289 integrity entries verified')
PY
curl --fail --location --retry 2 'https://downloads.godotengine.org/?version=4.7.2&flavor=stable&slug=macos.universal.zip&platform=macos.universal' -o "$TOOLS/godot.zip"
unzip -q "$TOOLS/godot.zip" -d "$TOOLS"
GODOT="$TOOLS/Godot.app/Contents/MacOS/Godot"
test "$("$GODOT" --version)" = '4.7.2.stable.official.ed1daf0bf'
"$GODOT" --version
curl --fail --location --retry 2 'https://downloads.godotengine.org/?version=4.7.2&flavor=stable&slug=export_templates.tpz&platform=templates' -o "$TOOLS/templates.tpz"
unzip -q "$TOOLS/templates.tpz" 'templates/ios.zip' -d "$TOOLS"
test -s "$TOOLS/templates/ios.zip"
cp -R out/recovered/game out/port
cp -R ios/game/. out/port/
# Retain original config as evidence, but load the editable iOS project settings.
cp out/port/project.binary out/evidence/original-release-project.binary
rm out/port/project.binary
python3 - <<'PORTPY'
import hashlib,json,pathlib
for name,digest in json.loads(pathlib.Path('ios/SOURCE_OVERLAY_MANIFEST.json').read_text()).items():
 assert hashlib.sha256(pathlib.Path(name).read_bytes()).hexdigest()==digest,name
print('iOS source overlay integrity verified')
PORTPY
"$GODOT" --headless --path out/port --script "$ROOT/ios/ci/check_project_settings.gd"
"$GODOT" --headless --path out/port --export-pack 'iOS Port Source Proof' "$ROOT/out/ios-source-proof.pck"
"$GODOT" --headless --path "$TOOLS/blank" --script "$ROOT/ios/ci/verify_port_scripts.gd" -- "$ROOT/out/ios-source-proof.pck" "$ROOT/ios/ci/EXPECTED_FORK_SCRIPT_OUTPUTS.json"
mkdir -p out/port-settings out/port-packs
"$GODOT" --headless --path out/port --script "$ROOT/ios/ci/save_port_settings.gd" -- "$ROOT/out/port-settings/shipping.project.binary" "$ROOT/out/port-settings/capture.project.binary"
"$GODOT" --headless --path "$TOOLS/blank" --script "$ROOT/ios/ci/build_port_packs.gd" -- "$ROOT/out/recovered/proof/chop-drop-current-complete.pck" "$ROOT/out/recovered/proof/COMPLETE_RUNTIME_PACK_MANIFEST.json" "$ROOT/ios/ci/compiled-paths.json" "$ROOT/out/ios-source-proof.pck" "$ROOT/out/port-packs" "$ROOT/out/port-settings"
cp out/port-packs/IOS_*_PACK_MANIFEST.json out/evidence/
mkdir -p out/export-shell
cp ci/approved-store-icon-512.png out/export-shell/icon.png
GODOT_IOS_TEMPLATE="$TOOLS/templates/ios.zip" python3 - <<'PY'
from pathlib import Path
import os
Path('out/export-shell/project.godot').write_text('''config_version=5
[application]
config/name="Chop Drop"
run/main_scene="res://shell.tscn"
config/icon="res://icon.png"
[display]
window/size/viewport_width=720
window/size/viewport_height=1280
window/handheld/orientation=1
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
''')
Path('out/export-shell/shell.tscn').write_text('[gd_scene format=3]\n[node name="ExportShell" type="Node"]\n')
Path('out/export-shell/export_presets.cfg').write_text('''[preset.0]
name="iOS TestFlight"
platform="iOS"
runnable=false
export_filter="all_resources"
include_filter=""
exclude_filter=""
script_export_mode=2
[preset.0.options]
application/app_store_team_id="9ZM937749B"
application/bundle_identifier="ng.kasu.chopdrop"
application/short_version="1.0.0"
application/version="1"
application/export_project_only=true
application/targeted_device_family=0
application/min_ios_version="16.0"
icons/app_store_1024x1024="res://icon.png"
''' + 'custom_template/release="' + os.environ['GODOT_IOS_TEMPLATE'] + '"\n')
PY
"$GODOT" --headless --path out/export-shell --export-release 'iOS TestFlight' "$ROOT/out/ios/ChopDrop.zip"
test -f out/ios/ChopDrop.xcodeproj/project.pbxproj
python3 "$RELEASE_CI/prepare-export-metadata.py"
python3 "$RELEASE_CI/verify-release-bundle.py" pack out/port-packs/IOS_SHIPPING_PACK_MANIFEST.json "$RELEASE_CI/APPROVED_SHIPPING_MANIFEST.json"
cp out/port-packs/chop-drop-ios-shipping.pck out/ios/ChopDrop.pck
shasum -a 256 out/ios/ChopDrop.pck
xcodebuild -project out/ios/ChopDrop.xcodeproj -scheme ChopDrop -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$ROOT/out/DerivedData" ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
APP="$ROOT/out/DerivedData/Build/Products/Release-iphoneos/ChopDrop.app"
test -d "$APP"
python3 "$RELEASE_CI/verify-release-bundle.py" bundle "$APP" "$ROOT/out/port-packs/chop-drop-ios-shipping.pck"
xcrun vtool -show-build "$APP/ChopDrop" > out/evidence/DEVICE_BUILD_VERSION.txt
printf '%s\n' 'Pinned 6427f60 game; shipping pack only. No capture fixture, simulator or additional UI run.' > out/evidence/RELEASE_SCOPE.txt
