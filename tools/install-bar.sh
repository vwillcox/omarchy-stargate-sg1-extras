#!/bin/bash
# Build the SGC bar (vwillcox.sgc-bar) from this system's own stock bar and put
# it in ~/.config/omarchy/plugins. The patcher checks every edit before
# writing.
#
#   install-bar.sh                 what install.sh runs: if the stock bar has
#                                  changed too much to patch, install the copy
#                                  bundled with these extras instead
#   install-bar.sh --after-update  what the post-update hook runs: if it can't
#                                  be patched, keep the installed bar and fail;
#                                  if the rebuilt bar differs and is in use,
#                                  restart the shell, which keeps a loaded
#                                  bar's QML until then
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ID="vwillcox.sgc-bar"
BUNDLED="$(dirname "$HERE")/plugins/$ID"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STOCK_BAR="${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/bar"
PLUGINS="$CFG/omarchy/plugins"
DEST="$PLUGINS/$ID"
after_update=false
[[ ${1:-} == "--after-update" ]] && after_update=true

mkdir -p "$PLUGINS"
# Dot-folders are skipped by the shell's plugin scan.
work=$(mktemp -d "$PLUGINS/.sgc-bar.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/new"

if [[ -d $STOCK_BAR ]] && cp -a "$STOCK_BAR/." "$work/new/" &&
  python3 -B "$HERE/patch_sgc_bar.py" "$work/new" >/dev/null &&
  cp "$BUNDLED/GateTimeline.js" "$work/new/"; then
  message="built from this system's stock bar."
elif [[ $after_update == true ]]; then
  echo "SGC bar: the stock bar has changed too much to patch; kept the installed one." >&2
  exit 1
else
  rm -rf "$work/new"
  cp -a "$BUNDLED" "$work/new"
  message="the stock bar has changed since these extras were made; installed the bundled copy instead."
fi

if [[ -d $DEST ]] && diff -rq "$work/new" "$DEST" >/dev/null; then
  echo "SGC bar: already up to date."
  exit 0
fi

# Swap the whole folder, so files the stock bar has dropped go too; in one
# step where mv can, so the shell never sees the bar missing.
if [[ -d $DEST ]]; then
  mv --exchange -T "$work/new" "$DEST" 2>/dev/null ||
    { mv "$DEST" "$work/old" && mv "$work/new" "$DEST"; }
else
  mv "$work/new" "$DEST"
fi
echo "SGC bar: $message"

if [[ $after_update == true && $(jq -r '.bar.id // ""' "$CFG/omarchy/shell.json" 2>/dev/null) == "$ID" ]]; then
  omarchy-restart-shell || true
fi
