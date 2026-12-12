#!/usr/bin/env bash
# Check that the online-script index is signed with the key that goes into the ISO.
# The build-iso workflow runs this before building: an ISO with the public key refuses an index that
# is unsigned or signed with another key, so such an ISO must never be published.
# Usage: scripts/check-signature.sh   (from anywhere in the repository; needs minisign)
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
PUB=linux/overlay/etc/rescue/online-scripts.pub
IDX=scripts/index.txt
SIG=scripts/index.txt.minisig
fail() { printf '\nSIGNATURE CHECK FAILED: %s\n\nWhat to do: %s\n(Steps: scripts/README.md, "Signing key".)\n' "$1" "$2" >&2; exit 1; }

command -v minisign >/dev/null || fail "minisign is not installed on this machine." "install it (Ubuntu: apt-get install minisign)."
[ -s "$PUB" ] || fail "$PUB is missing." \
  "create the key pair on your PC and commit the PUBLIC key (the .pub file) as $PUB."
[ -s "$IDX" ] || fail "$IDX is missing." "run scripts/make-index.sh and commit its output."
[ -s "$SIG" ] || fail "$SIG is missing: $IDX has not been signed." \
  "sign $IDX on your PC (minisign -S -s <your secret key> -m index.txt) and commit index.txt.minisig next to it."
if ! out="$(minisign -V -p "$PUB" -m "$IDX" -x "$SIG" 2>&1)"; then
  fail "$IDX does not match $SIG ($out). Either index.txt changed after it was signed, or it was signed with a different key than $PUB." \
    "sign the current $IDX again with your secret key and commit the new index.txt.minisig."
fi
echo "Signature OK: $IDX is signed with the key in $PUB."
echo "$out" | sed -n 's/^Trusted comment: /Signed: /p'
