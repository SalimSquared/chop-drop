#!/usr/bin/env bash
# Only public certificate/profile files are read back from the existing private repo.
set -euo pipefail
set +x
umask 077
: "${RUNNER_TEMP:?}" "${GITHUB_RUN_ID:?}" "${GITHUB_REPOSITORY:?}" "${GH_TOKEN:?}"
SIGNING_DIR="$RUNNER_TEMP/chop-drop-signing-$GITHUB_RUN_ID"
CALLBACK="ios/signing-callback/$GITHUB_RUN_ID"
for attempt in $(seq 1 36); do
  ready=1
  for name in AppleDistribution.cer ChopDrop.mobileprovision; do
    if ! gh api "repos/$GITHUB_REPOSITORY/contents/$CALLBACK/$name?ref=ios-production-settings" \
      --jq '.content' 2>/dev/null | base64 --decode > "$SIGNING_DIR/$name.tmp"; then ready=0; fi
    if ! test -s "$SIGNING_DIR/$name.tmp"; then ready=0; fi
  done
  if test "$ready" = 1; then
    mv "$SIGNING_DIR/AppleDistribution.cer.tmp" "$SIGNING_DIR/AppleDistribution.cer"
    mv "$SIGNING_DIR/ChopDrop.mobileprovision.tmp" "$SIGNING_DIR/ChopDrop.mobileprovision"
    break
  fi
  sleep 10
done
test -s "$SIGNING_DIR/AppleDistribution.cer"
test -s "$SIGNING_DIR/ChopDrop.mobileprovision"
openssl x509 -inform DER -in "$SIGNING_DIR/AppleDistribution.cer" -out "$SIGNING_DIR/distribution.pem"
openssl x509 -in "$SIGNING_DIR/distribution.pem" -pubkey -noout | openssl pkey -pubin -outform DER > "$SIGNING_DIR/cert.pub"
openssl pkey -in "$SIGNING_DIR/distribution.key" -pubout -outform DER > "$SIGNING_DIR/key.pub"
cmp "$SIGNING_DIR/cert.pub" "$SIGNING_DIR/key.pub"
security cms -D -i "$SIGNING_DIR/ChopDrop.mobileprovision" > "$SIGNING_DIR/profile.plist"
python3 - <<'PY'
import datetime,hashlib,json,os,pathlib,plistlib
root=pathlib.Path(os.environ['RUNNER_TEMP'])/('chop-drop-signing-'+os.environ['GITHUB_RUN_ID'])
p=plistlib.loads((root/'profile.plist').read_bytes())
cert=(root/'AppleDistribution.cer').read_bytes()
assert p['TeamIdentifier']==['9ZM937749B'], 'Wrong signing team'
e=p['Entitlements']
assert e['application-identifier']=='9ZM937749B.ng.kasu.chopdrop', 'Wrong bundle profile'
assert e.get('get-task-allow') is False, 'Profile permits debugging'
assert not p.get('ProvisionedDevices') and not p.get('ProvisionsAllDevices'), 'Not App Store distribution'
assert p['DeveloperCertificates']==[cert], 'Profile uses a different distribution certificate'
assert p['ExpirationDate'] > datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
(root/'profile.uuid').write_text(p['UUID'])
(root/'certificate.sha1').write_text(hashlib.sha1(cert).hexdigest().upper())
pathlib.Path('out/evidence/SIGNING_PUBLIC_RECEIPT.json').write_text(json.dumps({
 'run_id':os.environ['GITHUB_RUN_ID'],'team_id':'9ZM937749B','bundle_id':'ng.kasu.chopdrop',
 'profile_uuid':p['UUID'],'certificate_sha256':hashlib.sha256(cert).hexdigest(),
 'private_key_exported':False,'certificate_public_key_matches_runner_key':True,
 'profile_scope_verified':'App Store distribution for ng.kasu.chopdrop only'
},indent=2)+'\n')
PY
printf '%s\n' 'Certificate and App Store profile match this runner key and exact app.'
