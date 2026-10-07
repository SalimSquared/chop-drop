#!/usr/bin/env bash
# Candidate CI job. Dispatch only after included allowance/no-extra-spend verification.
set -euo pipefail
ROOT="$PWD"
TOOLS="$RUNNER_TEMP/chop-drop-tools"
mkdir -p "$TOOLS" out/evidence out/ios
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
cp -R out/recovered/game out/compile
python3 - <<'PY'
from pathlib import Path
p=Path('out/compile/project.godot')
s=p.read_text()
s=s.replace('enabled=PackedStringArray("res://addons/chop_motion/plugin.cfg", "res://addons/chop_rewarded/plugin.cfg")','enabled=PackedStringArray()')
p.write_text(s)
Path('out/compile/export_presets.cfg').write_text('[preset.0]\nname="Source proof"\nplatform="Linux"\nrunnable=false\nexport_filter="all_resources"\ninclude_filter=""\nexclude_filter="*.proof.json"\nscript_export_mode=2\n[preset.0.options]\nbinary_format/architecture="x86_64"\n')
PY
"$GODOT" --headless --path out/compile --export-pack 'Source proof' "$ROOT/out/source-proof.pck"
mkdir -p "$TOOLS/blank"
"$GODOT" --headless --path "$TOOLS/blank" --script "$ROOT/ci/verify_compiled_source.gd" -- "$ROOT/out/source-proof.pck" "$ROOT/out/recovered/proof/RETOKENIZATION_RESULTS.json"
"$GODOT" --headless --path "$TOOLS/blank" --main-pack "$ROOT/out/recovered/proof/chop-drop-current-complete.pck" --script "$ROOT/out/recovered/proof/probe_current_ui_logic.gd" -- --test-mode --economy-test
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
"$GODOT" --headless --path out/port --script "$ROOT/ios/tests/test_ios_adapters.gd" -- --test-mode
"$GODOT" --headless --path out/port --script "$ROOT/ios/tests/test_power_clearance.gd" -- --test-mode --economy-test
"$GODOT" --headless --path out/port --export-pack 'iOS Port Source Proof' "$ROOT/out/ios-source-proof.pck"
"$GODOT" --headless --path "$TOOLS/blank" --script "$ROOT/ios/ci/verify_port_scripts.gd" -- "$ROOT/out/ios-source-proof.pck" "$ROOT/ios/ci/EXPECTED_FORK_SCRIPT_OUTPUTS.json"
mkdir -p out/port-settings out/port-packs
"$GODOT" --headless --path out/port --script "$ROOT/ios/ci/save_port_settings.gd" -- "$ROOT/out/port-settings/shipping.project.binary" "$ROOT/out/port-settings/capture.project.binary"
"$GODOT" --headless --path "$TOOLS/blank" --script "$ROOT/ios/ci/build_port_packs.gd" -- "$ROOT/out/recovered/proof/chop-drop-current-complete.pck" "$ROOT/out/recovered/proof/COMPLETE_RUNTIME_PACK_MANIFEST.json" "$ROOT/ios/ci/compiled-paths.json" "$ROOT/out/ios-source-proof.pck" "$ROOT/out/port-packs" "$ROOT/out/port-settings"
"$GODOT" --headless --path "$TOOLS/blank" --main-pack "$ROOT/out/port-packs/chop-drop-ios-shipping.pck" --script "$ROOT/ios/ci/probe_current_ui_logic.gd" -- --test-mode --economy-test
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
name="iOS Simulator"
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
application/min_ios_version="15.0"
icons/app_store_1024x1024="res://icon.png"
''' + 'custom_template/release="' + os.environ['GODOT_IOS_TEMPLATE'] + '"\n')
PY
"$GODOT" --headless --path out/export-shell --export-release 'iOS Simulator' "$ROOT/out/ios/ChopDrop.zip"
test -f out/ios/ChopDrop.xcodeproj/project.pbxproj
cp out/port-packs/chop-drop-ios-capture.pck out/ios/ChopDrop.pck
shasum -a 256 out/ios/ChopDrop.pck
xcodebuild -project out/ios/ChopDrop.xcodeproj -scheme ChopDrop -configuration Release -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath "$ROOT/out/DerivedData" ARCHS=x86_64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
APP="$ROOT/out/DerivedData/Build/Products/Release-iphonesimulator/ChopDrop.app"
test -d "$APP"
# Simulator-only ad-hoc signature uses no certificate, key or Apple account.
codesign --force --sign - "$APP"
xcrun simctl list devices available --json > out/evidence/simulator-devices.json
xcrun simctl list devicetypes --json > out/evidence/simulator-device-types.json
xcrun simctl list runtimes --json > out/evidence/simulator-runtimes.json
DEVICE="$(python3 - <<'PY'
import json,os,subprocess
items=json.load(open('out/evidence/simulator-devices.json'))['devices']
mode=os.environ.get('IOS_CAPTURE_DEVICE','large')
if mode=='small':
 types=json.load(open('out/evidence/simulator-device-types.json'))['devicetypes']
 choices=[d for d in types if d['name']=='iPhone SE (3rd generation)'] or [d for d in types if d['name']=='iPhone 13 mini']
 assert choices,'No supported small iPhone device type is installed'
 runtimes=json.load(open('out/evidence/simulator-runtimes.json'))['runtimes']
 available=[r for r in runtimes if r.get('isAvailable') and r['name'].startswith('iOS 26.4')]
 assert available,'Required iOS 26.4 runtime unavailable'
 device=choices[0];runtime=available[0]
 uid=subprocess.check_output(['xcrun','simctl','create','Chop Drop Small iPhone',device['identifier'],runtime['identifier']],text=True).strip()
else:
 choices=[(runtime,d) for runtime,devices in items.items() if 'iOS-26-4' in runtime for d in devices if d.get('isAvailable') and d['name']=='iPhone 17 Pro Max']
 assert choices,'No large iPhone 17 Pro Max simulator is available'
 runtime,device=choices[0];uid=device['udid']
json.dump({'scope':mode,'device':device,'runtime':runtime,'udid':uid},open('out/evidence/selected-device.json','w'),indent=2)
print(uid)
PY
)"
xcrun simctl boot "$DEVICE"
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl install "$DEVICE" "$APP"
xcrun simctl launch "$DEVICE" ng.kasu.chopdrop
CONTAINER="$(xcrun simctl get_app_container "$DEVICE" ng.kasu.chopdrop data)"
STATE_FILE=""
for attempt in $(seq 1 90); do
 STATE_FILE="$(find "$CONTAINER" -name ios-capture-state.txt -print -quit)"
 test -n "$STATE_FILE" && break
 sleep 1
done
test -n "$STATE_FILE"
for stage in initial settings new-run-confirm guide collection-left collection-right pause-resume loss; do
 ready=0
 for attempt in $(seq 1 90); do
  state="$(cat "$STATE_FILE")"
  case "$state" in error:*) printf 'Fixture failed: %s\n' "$state"; exit 1;; esac
  if test "$state" = "$stage-ready"; then ready=1; break; fi
  sleep 1
 done
 test "$ready" = 1
 case "$stage" in
  initial|settings|guide|loss) xcrun simctl io "$DEVICE" screenshot "out/evidence/ios-$stage.png";;
 esac
 printf '%s' "$stage" > "$(dirname "$STATE_FILE")/ios-capture-command.txt"
done
for attempt in $(seq 1 30); do
 state="$(cat "$STATE_FILE")"
 test "$state" = 'complete:visual-and-interrupted-flows' && break
 case "$state" in error:*) printf 'Fixture failed: %s\n' "$state"; exit 1;; esac
 sleep 1
done
test "$state" = 'complete:visual-and-interrupted-flows'
cp "$(dirname "$STATE_FILE")/ios-capture-results.json" out/evidence/
xcrun simctl shutdown "$DEVICE"
printf '%s\n' 'Actual iPhone simulator screenshots of a separate QA capture variant. Shipping pack excludes the fixture. Guide Slide pose held; lifecycle notification simulation is not physical-device QA. No TestFlight upload or App Store publication.' > out/evidence/SCOPE.txt
