#!/bin/bash
# Install the extras for the stargate-sg1 theme: the SGC bar plugin, the SGC
# lock screen and startup cover, the theme-set and post-update hooks, the gate wallpaper,
# bar-label and lock switches, and the Michroma / Share Tech Mono fonts. (The
# SGC login screen needs root, so it's a step of its own: see the end.) The theme itself (colours, shell styling, wallpapers,
# sounds) comes from https://github.com/vwillcox/omarchy-stargate-sg1-theme and
# must be installed first: the hook uses its video and sounds. Built for
# Omarchy 4.6. Safe to re-run (after an Omarchy update, re-run it to rebuild
# the bar from the new stock bar).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
THEME="$CFG/omarchy/themes/stargate-sg1"
HOOKS="$CFG/omarchy/hooks"
STOCK_BAR="${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/bar"
SGC_BAR="vwillcox.sgc-bar"

if [[ ! -f $THEME/colors.toml ]]; then
  echo "The stargate-sg1 theme isn't installed. Install it first:" >&2
  echo "  omarchy theme install https://github.com/vwillcox/omarchy-stargate-sg1-theme" >&2
  exit 1
fi

# The bar and the wallpaper sync are written against Omarchy 4.6: its bar
# (widget pool, centre sections) and OWE playing video backgrounds.
version=$(omarchy version 2>/dev/null || true)
if [[ $version =~ ^([0-9]+)\.([0-9]+) ]] &&
  ((BASH_REMATCH[1] < 4 || (BASH_REMATCH[1] == 4 && BASH_REMATCH[2] < 6))); then
  echo "These extras are built for Omarchy 4.6 or later; this is Omarchy $version." >&2
  echo "Run 'omarchy update' first, or the SGC bar won't load." >&2
  exit 1
fi

missing=()
for cmd in pw-play jq python3 ffmpeg magick; do
  command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
python3 -c 'import numpy' 2>/dev/null || missing+=("python-numpy")

mkdir -p "$CFG/omarchy/plugins/$SGC_BAR" "$HOOKS/theme-set.d" "$HOOKS/post-update.d" \
  "$HOME/.local/bin" "$HOME/.local/share/fonts/sgc"

# The SGC bar is the stock bar with the gate console patched in. Patch this
# system's own stock bar so it matches the installed Omarchy; the patcher
# checks every edit before writing, and if the stock bar has changed too much,
# fall back to the copy built when the extras were released.
build=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/sgc-bar.XXXXXX")
if [[ -d $STOCK_BAR ]] && cp -a "$STOCK_BAR/." "$build/" &&
  python3 -B "$HERE/tools/patch_sgc_bar.py" "$build" &&
  cp "$HERE/plugins/$SGC_BAR/GateTimeline.js" "$build/"; then
  cp -a "$build/." "$CFG/omarchy/plugins/$SGC_BAR/"
  echo "SGC bar: built from this system's stock bar."
else
  cp -a "$HERE/plugins/$SGC_BAR/." "$CFG/omarchy/plugins/$SGC_BAR/"
  echo "SGC bar: the stock bar has changed since these extras were made; installed the bundled copy instead." >&2
fi

# The SGC lock screen, built from this system's stock lock the same way. If it
# can't be, Omarchy's own lock stays.
if ! "$HERE/login/install-lock.sh"; then
  echo "SGC lock: not installed; Omarchy's lock screen stays." >&2
fi

# The SGC startup cover (after login, while the desktop starts), from the
# gate-room pictures the lock's install cuts. If it can't be, Omarchy's stays.
if ! "$HERE/login/install-startup-cover.sh"; then
  echo "SGC startup cover: not installed; Omarchy's own stays." >&2
fi

install -m 755 "$HERE/hooks/stargate-sg1.sh" "$HOOKS/theme-set.d/stargate-sg1.sh"
# After each Omarchy update: rebuild the lock (and refresh the login screen)
# from the updated stock files. It needs to know where these extras are.
sed "s|@EXTRAS@|$HERE|" "$HERE/hooks/post-update.sh" >"$HOOKS/post-update.d/stargate-sg1.sh"
chmod 755 "$HOOKS/post-update.d/stargate-sg1.sh"
for bin in "$HERE"/bin/omarchy-sgc-*; do
  install -m 755 "$bin" "$HOME/.local/bin/$(basename "$bin")"
done
cp -a "$HERE"/fonts/*.ttf "$HOME/.local/share/fonts/sgc/"
fc-cache -f "$HOME/.local/share/fonts" >/dev/null

# OWE brings the gate loop back at login by itself. Older extras installed a
# post-boot hook that restarted mpvpaper; replace it with the retired no-op.
if [[ -f $HOOKS/post-boot.d/stargate-sg1.sh ]]; then
  install -m 755 "$HERE/hooks/post-boot.sh" "$HOOKS/post-boot.d/stargate-sg1.sh"
fi

omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true

if ((${#missing[@]})); then
  echo
  echo "Missing: ${missing[*]}. Sounds need pw-play (PipeWire); the hook and the"
  echo "label switch need jq; building the bar needs python3; the lock and login"
  echo "screens need ffmpeg, ImageMagick (magick) and python-numpy."
fi

echo
if [[ $(cat "${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme.name" 2>/dev/null) == "stargate-sg1" ]]; then
  echo "Re-applying stargate-sg1 to bring up the gate and the SGC bar..."
  # The shell keeps a loaded bar's QML until it restarts, so a bar rebuilt in
  # place needs one. When the SGC bar wasn't active yet, the hook swaps it in
  # and restarts the shell itself.
  sgc_bar_active=false
  [[ $(jq -r '.bar.id // ""' "$CFG/omarchy/shell.json" 2>/dev/null) == "$SGC_BAR" ]] && sgc_bar_active=true
  # Wait for the theme's hooks too, so the restart can't cut across them.
  OMARCHY_THEME_WAIT=1 omarchy theme set stargate-sg1
  if [[ $sgc_bar_active == true ]]; then
    omarchy-restart-shell >/dev/null 2>&1 || true
  fi
else
  echo "Installed. Apply the theme with: omarchy theme set stargate-sg1"
fi

if [[ -d $CFG/omarchy/plugins/vwillcox.sgc-lock ]]; then
  echo
  echo "Optional: the gate room at boot as well, as the login screen (needs root):"
  echo "  sudo $HERE/login/install-login-screen.sh ${XDG_CACHE_HOME:-$HOME/.cache}/sgc-login/assets"
fi
