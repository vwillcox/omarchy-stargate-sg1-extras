#!/bin/bash
# Build the SGC lock screen (vwillcox.sgc-lock) from this system's own stock
# lock: cut the gate-room pictures from the theme's gate loop (once, cached),
# copy /usr/share/omarchy/shell/plugins/lock, patch it with
# tools/patch_sgc_lock.py and put it in ~/.config/omarchy/plugins. Run by
# install.sh, and by the post-update hook after every Omarchy update so the
# clone keeps up with the stock lock.
#
# It doesn't switch the lock: omarchy-sgc-lock on/off does (the theme-set hook
# runs it). If the stock lock has moved on so the patch no longer applies, the
# old clone is switched off and removed, so Omarchy's own lock takes over.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(dirname "$HERE")"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
VIDEO="$CFG/omarchy/themes/stargate-sg1/backgrounds/gate-loop.mp4"
ASSETS="${XDG_CACHE_HOME:-$HOME/.cache}/sgc-login/assets"
STOCK_LOCK="${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/lock"
PLUGINS="$CFG/omarchy/plugins"
ID="vwillcox.sgc-lock"
DEST="$PLUGINS/$ID"

fail() {
  echo "SGC lock: $*" >&2
  exit 1
}

for cmd in ffmpeg ffprobe magick python3; do
  command -v "$cmd" >/dev/null 2>&1 || fail "needs $cmd"
done
python3 -c 'import numpy' 2>/dev/null || fail "needs python-numpy"
[[ -f $VIDEO ]] || fail "the theme's gate loop isn't there: $VIDEO"
[[ -f $STOCK_LOCK/Service.qml ]] || fail "no stock lock at $STOCK_LOCK"

# The pictures, cut again only when the video or the cutter changes.
builder="$REPO/tools/build_sgc_login_assets.py"
if [[ ! -f $ASSETS/scene.json || $VIDEO -nt $ASSETS/scene.json || $builder -nt $ASSETS/scene.json ]]; then
  echo "SGC lock: cutting the gate room from the theme's gate loop..."
  rm -rf "$ASSETS.new"
  python3 -I -B "$builder" "$VIDEO" "$ASSETS.new"
  rm -rf "$ASSETS"
  mv "$ASSETS.new" "$ASSETS"
fi

mkdir -p "$PLUGINS"
# Dot-folders are skipped by the plugin scan, as omarchy-plugin-clone's are.
stage=$(mktemp -d "$PLUGINS/.sgc-lock.XXXXXX")
trap 'rm -rf "$stage"' EXIT
cp -a "$STOCK_LOCK/." "$stage/"
if ! python3 -I -B "$REPO/tools/patch_sgc_lock.py" "$stage" "$HERE"; then
  if [[ -d $DEST ]]; then
    "$REPO/bin/omarchy-sgc-lock" off >/dev/null 2>&1 || true
    rm -rf "$DEST"
  fi
  fail "Omarchy's lock has changed too much for the SGC lock; keeping Omarchy's own lock."
fi
cp -a "$ASSETS" "$stage/assets"

rm -rf "$DEST.old"
[[ -d $DEST ]] && mv "$DEST" "$DEST.old"
mv "$stage" "$DEST"
rm -rf "$DEST.old"
trap - EXIT

omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
echo "SGC lock: built from this system's stock lock."
