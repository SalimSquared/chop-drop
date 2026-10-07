#!/usr/bin/env bash
# Run only on the approved one-build hosted macOS job after the upload secret exists.
set -euo pipefail
set +x
umask 077
test "$(uname -s)" = Darwin
: "${RUNNER_TEMP:?}" "${GITHUB_RUN_ID:?}"
SIGNING_DIR="$RUNNER_TEMP/chop-drop-signing-$GITHUB_RUN_ID"
mkdir -p "$SIGNING_DIR" out/public-signing-request
openssl genrsa -out "$SIGNING_DIR/distribution.key" 2048
openssl req -new -sha256 -key "$SIGNING_DIR/distribution.key" \
  -subj '/CN=Chop Drop one-build distribution/O=Salim Salim' \
  -out out/public-signing-request/ChopDrop.certSigningRequest
openssl req -in out/public-signing-request/ChopDrop.certSigningRequest -verify -noout
openssl req -in out/public-signing-request/ChopDrop.certSigningRequest -pubkey -noout \
  | openssl pkey -pubin -outform DER \
  | shasum -a 256 > out/public-signing-request/public-key.sha256
python3 - <<'PY'
import json,os,pathlib
pathlib.Path('out/public-signing-request/request.json').write_text(json.dumps({
 'run_id':os.environ['GITHUB_RUN_ID'],
 'approved_game_commit':'6427f60a1e122805aa895f272d30258704d6cd17',
 'team_id':'9ZM937749B','bundle_id':'ng.kasu.chopdrop',
 'callback_path':'ios/signing-callback/'+os.environ['GITHUB_RUN_ID'],
 'scope':'Public CSR only. The distribution private key remains on this runner and is deleted at job end.'
},indent=2)+'\n')
PY
printf '%s\n' 'Public CSR ready; no private key is an artifact.'
