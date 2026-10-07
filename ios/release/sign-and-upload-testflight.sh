#!/usr/bin/env bash
# Manual signing of the approved device archive; App Store Connect upload only.
set -euo pipefail
set +x
umask 077
: "${RUNNER_TEMP:?}" "${GITHUB_RUN_ID:?}" "${ASC_UPLOAD_PRIVATE_KEY:?}"
SIGNING_DIR="$RUNNER_TEMP/chop-drop-signing-$GITHUB_RUN_ID"
RELEASE_CI="$(cd "$(dirname "$0")" && pwd)"
KEYCHAIN="$SIGNING_DIR/keychain-db"
PROFILE_UUID="$(cat "$SIGNING_DIR/profile.uuid")"
IDENTITY="$(cat "$SIGNING_DIR/certificate.sha1")"
openssl rand -hex 32 > "$SIGNING_DIR/keychain-password"
KEYCHAIN_PASSWORD="$(cat "$SIGNING_DIR/keychain-password")"
security list-keychains -d user > "$SIGNING_DIR/original-keychains.txt"
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security set-keychain-settings -lut 1200 "$KEYCHAIN"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
openssl pkcs12 -export -inkey "$SIGNING_DIR/distribution.key" -in "$SIGNING_DIR/distribution.pem" \
  -out "$SIGNING_DIR/identity.p12" -passout "file:$SIGNING_DIR/keychain-password"
security import "$SIGNING_DIR/identity.p12" -k "$KEYCHAIN" -P "$KEYCHAIN_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security >/dev/null
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN" >/dev/null
python3 - "$KEYCHAIN" "$SIGNING_DIR/original-keychains.txt" <<'PY'
import pathlib,shlex,subprocess,sys
existing=shlex.split(pathlib.Path(sys.argv[2]).read_text())
subprocess.run(['security','list-keychains','-d','user','-s',sys.argv[1],*existing],check=True)
PY
mkdir -p "$HOME/Library/MobileDevice/Provisioning Profiles"
cp "$SIGNING_DIR/ChopDrop.mobileprovision" "$HOME/Library/MobileDevice/Provisioning Profiles/$PROFILE_UUID.mobileprovision"
export SIGNING_IDENTITY="$IDENTITY" SIGNING_PROFILE_UUID="$PROFILE_UUID"
python3 - <<'PY'
import os,pathlib,plistlib
pathlib.Path('out/ExportOptions.plist').write_bytes(plistlib.dumps({
 'method':'app-store-connect','destination':'export','signingStyle':'manual',
 'teamID':'9ZM937749B','signingCertificate':os.environ['SIGNING_IDENTITY'],
 'provisioningProfiles':{'ng.kasu.chopdrop':os.environ['SIGNING_PROFILE_UUID']},
 'manageAppVersionAndBuildNumber':False,'uploadSymbols':True
}))
PY
# Reuse the verified device build and archive with explicit manual signing.
# No automatic provisioning updates, certificate creation, or other grants.
xcodebuild -project out/ios/ChopDrop.xcodeproj -scheme ChopDrop -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -archivePath "$PWD/out/ChopDrop.xcarchive" \
  -derivedDataPath "$PWD/out/DerivedData" ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=9ZM937749B CODE_SIGN_IDENTITY="$IDENTITY" \
  PROVISIONING_PROFILE_SPECIFIER="$PROFILE_UUID" CODE_SIGNING_ALLOWED=YES CODE_SIGNING_REQUIRED=YES \
  archive 2>&1 | tee out/evidence/archive.log
python3 "$RELEASE_CI/verify-release-bundle.py" bundle \
  "$PWD/out/ChopDrop.xcarchive/Products/Applications/ChopDrop.app" "$PWD/out/port-packs/chop-drop-ios-shipping.pck"
xcodebuild -exportArchive -archivePath "$PWD/out/ChopDrop.xcarchive" \
  -exportOptionsPlist "$PWD/out/ExportOptions.plist" -exportPath "$PWD/out/export" \
  2>&1 | tee out/evidence/export.log
IPA="$PWD/out/export/ChopDrop.ipa"
test -s "$IPA"
mkdir -p "$SIGNING_DIR/ipa-audit"
unzip -q "$IPA" -d "$SIGNING_DIR/ipa-audit"
APP="$SIGNING_DIR/ipa-audit/Payload/ChopDrop.app"
codesign --verify --deep --strict "$APP"
python3 "$RELEASE_CI/verify-release-bundle.py" bundle "$APP" "$PWD/out/port-packs/chop-drop-ios-shipping.pck"
security cms -D -i "$APP/embedded.mobileprovision" > "$SIGNING_DIR/exported-profile.plist"
codesign -d --entitlements :- "$APP" > "$SIGNING_DIR/exported-entitlements.plist" 2> /dev/null
python3 - <<'PY'
import os,pathlib,plistlib
r=pathlib.Path(os.environ['RUNNER_TEMP'])/('chop-drop-signing-'+os.environ['GITHUB_RUN_ID'])
p=plistlib.loads((r/'exported-profile.plist').read_bytes())
e=plistlib.loads((r/'exported-entitlements.plist').read_bytes())
assert p['UUID']==os.environ['SIGNING_PROFILE_UUID']
assert e['application-identifier']=='9ZM937749B.ng.kasu.chopdrop'
assert e.get('get-task-allow') is False
PY
# User supplied this upload credential directly into encrypted GitHub Secrets.
# It is used only here by Apple's tool and is never printed or exported.
mkdir -p "$SIGNING_DIR/upload-keys"
printf '%s\n' "$ASC_UPLOAD_PRIVATE_KEY" > "$SIGNING_DIR/upload-keys/AuthKey_XBC758WSF2.p8"
unset ASC_UPLOAD_PRIVATE_KEY
export API_PRIVATE_KEYS_DIR="$SIGNING_DIR/upload-keys"
python3 "$RELEASE_CI/upload-with-apple-tool.py" "$IPA"
shasum -a 256 "$IPA" > out/evidence/IPA.sha256
printf '%s\n' 'Upload accepted by Apple tool. Processing and TestFlight availability require separate verification.'
