#!/bin/bash
# Install the SGC startup cover: what shows after login while the desktop
# starts, in place of Omarchy's black screen with its logo and a bar. The open
# gate (where the SGC login screen leaves off), the dialling console reporting
# the trip, and a walk into the event horizon when the desktop is ready.
#
#   login/install-startup-cover.sh              install, or update
#   login/install-startup-cover.sh --uninstall  put Omarchy's cover back
#
# No root: it's the user's session. Omarchy starts its cover from
# omarchy-launch-shell, so this puts a stand-in for that launcher ahead of
# Omarchy's on the session's PATH (~/.config/uwsm/env.d/60-sgc-cover), which
# runs Omarchy's own launcher with the cover's one line changed, and only
# while stargate-sg1 is the theme. Either way it takes effect from the next
# login. Run by install.sh, and by the post-update hook.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(dirname "$HERE")"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-sgc"
COVER="$DATA/cover"
BIN="$DATA/bin"
ENV_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/uwsm/env.d/60-sgc-cover"
ASSETS="${XDG_CACHE_HOME:-$HOME/.cache}/sgc-login/assets"

fail() {
  echo "SGC startup cover: $*" >&2
  exit 1
}

if [[ ${1:-} == --uninstall ]]; then
  rm -f "$ENV_FILE"
  rm -rf "$COVER" "$BIN/omarchy-launch-shell"
  rmdir "$BIN" "$DATA" 2>/dev/null || true
  echo "SGC startup cover: removed; Omarchy's own cover from the next login."
  exit 0
fi

for cmd in magick python3; do
  command -v "$cmd" >/dev/null 2>&1 || fail "needs $cmd"
done
python3 -c 'import numpy' 2>/dev/null || fail "needs python-numpy"
# The gate-room pictures the lock and login screens use, cut by install-lock.sh.
[[ -f $ASSETS/scene.json && -f $ASSETS/gate-open.webp && -f $ASSETS/gate-idle.webp ]] ||
  fail "the gate-room pictures aren't cut yet; run login/install-lock.sh (or install.sh) first"

mkdir -p "$DATA" "$BIN" "${ENV_FILE%/*}"
stage=$(mktemp -d "$DATA/.cover.XXXXXX")
chmod 755 "$stage"
trap 'rm -rf "$stage"' EXIT
python3 -I -B "$REPO/tools/build_sgc_cover_assets.py" "$ASSETS" "$stage" >/dev/null
cp "$HERE/cover/startup-cover.qml" "$HERE/qml/SgcPanel.qml" "$stage/"
install -m 755 "$HERE/cover/start-cover" "$stage/start-cover"

rm -rf "$COVER.old"
[[ -d $COVER ]] && mv "$COVER" "$COVER.old"
mv "$stage" "$COVER"
rm -rf "$COVER.old"
trap - EXIT

install -m 755 "$HERE/cover/omarchy-launch-shell" "$BIN/omarchy-launch-shell"
cat >"$ENV_FILE" <<EOF
# stargate-sg1 extras: the SGC startup cover's omarchy-launch-shell ahead of
# Omarchy's own (it runs Omarchy's, with the SGC cover while stargate-sg1 is
# the theme). Remove with login/install-startup-cover.sh --uninstall.
export PATH=$(printf '%q' "$BIN"):"\$PATH"
EOF

echo "SGC startup cover: installed; it shows from the next login."
