#!/usr/bin/env bash
set -eu
set +x
test -n "${RUNNER_TEMP:-}" && test -n "${GITHUB_RUN_ID:-}"
SIGNING_DIR="$RUNNER_TEMP/chop-drop-signing-$GITHUB_RUN_ID"
if test -f "$SIGNING_DIR/keychain-db"; then
  security delete-keychain "$SIGNING_DIR/keychain-db" >/dev/null 2>&1 || true
fi
if test -f "$SIGNING_DIR/profile.uuid"; then
  PROFILE_UUID="$(cat "$SIGNING_DIR/profile.uuid")"
  rm -f "$HOME/Library/MobileDevice/Provisioning Profiles/$PROFILE_UUID.mobileprovision"
fi
# Restore the original search list using its quoted, system-produced paths.
if test -f "$SIGNING_DIR/original-keychains.txt"; then
  python3 - "$SIGNING_DIR/original-keychains.txt" <<'PY'
import pathlib,shlex,subprocess,sys
paths=shlex.split(pathlib.Path(sys.argv[1]).read_text())
subprocess.run(['security','list-keychains','-d','user','-s',*paths],check=False,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
PY
fi
rm -rf "$SIGNING_DIR"
printf '%s\n' 'Temporary signing files and keychain deleted; runner is ephemeral.'
