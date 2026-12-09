#!/bin/bash
# stargate-sg1 theme integration:
#  - swaps the status bar to the SGC bar plugin, and back to whatever bar was
#    in use before when another theme is set
#  - makes the animated gate-room loop the background (OWE plays it), and
#    stops the mpvpaper player older versions of these extras used
#  - dials the gate once (sound) as the theme comes up, unless
#    omarchy-sgc-dial-sound has turned that off
#  - swaps the lock screen to the SGC lock (dial the gate to unlock), and back
#    to Omarchy's own when another theme is set; omarchy-sgc-lock checks the
#    SGC lock answers before trusting it with the screen
# Fall back to the current theme so a caller that runs the hooks without a name
# is not mistaken for a switch to some other theme.
THEME_NAME="${1:-$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null)}"
SHELL_JSON="$HOME/.config/omarchy/shell.json"
SGC_BAR="vwillcox.sgc-bar"
SGC_BAR_DIR="$HOME/.config/omarchy/plugins/$SGC_BAR"
PREVIOUS_BAR_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/stargate-sg1.previous-bar"
DIAL="$HOME/.config/omarchy/themes/stargate-sg1/sounds/dial.wav"
DIAL_OFF="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/toggles/sgc-dial-sound-off"
SGC_LOCK_DIR="$HOME/.config/omarchy/plugins/vwillcox.sgc-lock"

edit_shell_json() {
  local filter="$1" current new
  shift
  [[ -f $SHELL_JSON ]] || return 0
  current=$(<"$SHELL_JSON")
  new=$(jq --arg bar "$SGC_BAR" "$@" "$filter" <<<"$current") || return 0
  [[ -n $new && $new != "$current" ]] || return 0
  printf '%s\n' "$new" >"$SHELL_JSON"
}

# The shell hot-swaps the bar when bar.id changes, but a plugin bar loaded that
# way comes up without its registry widgets (menu, tray, network, audio...);
# only a fresh shell start builds it fully. Restart once theme-set (which still
# talks to the shell after the hooks) has finished.
restart_shell_after_theme_set() {
  setsid -f bash -c '
    for _ in {1..300}; do pgrep -f "^(/usr)?/bin/bash [^ ]*/bin/omarchy-theme-set " >/dev/null || break; sleep 0.1; done
    omarchy-restart-shell' >/dev/null 2>&1 </dev/null
}

current_bar() {
  jq -r '.bar.id // ""' "$SHELL_JSON" 2>/dev/null
}

if [[ $THEME_NAME == "stargate-sg1" ]]; then
  # No plugin (install.sh not run, or it failed): keep the user's bar.
  if [[ -f $SGC_BAR_DIR/manifest.json ]]; then
    previous_bar=$(current_bar)
    if [[ $previous_bar != "$SGC_BAR" ]]; then
      mkdir -p "${PREVIOUS_BAR_FILE%/*}"
      printf '%s\n' "$previous_bar" >"$PREVIOUS_BAR_FILE"
      edit_shell_json '.bar.id = $bar'
      restart_shell_after_theme_set
    fi
  fi
  omarchy-sgc-gate-toggle on
  # After theme-set (and any shell restart above) has finished: the lock is
  # switched through the shell, and checked once it is running.
  if [[ -f $SGC_LOCK_DIR/manifest.json ]] && command -v omarchy-sgc-lock >/dev/null 2>&1; then
    setsid -f bash -c '
      for _ in {1..300}; do pgrep -f "^(/usr)?/bin/bash [^ ]*/bin/omarchy-theme-set " >/dev/null || break; sleep 0.1; done
      sleep 1
      omarchy-sgc-lock on' >/dev/null 2>&1 </dev/null
  fi
  if [[ ! -e $DIAL_OFF && -f $DIAL ]] && command -v pw-play >/dev/null 2>&1; then
    nohup pw-play "$DIAL" >/dev/null 2>&1 &
    disown
  fi
else
  # Only hand the bar back if it is still ours: another theme's hook may
  # already have put its own bar in.
  if [[ $(current_bar) == "$SGC_BAR" ]]; then
    previous_bar=$(cat "$PREVIOUS_BAR_FILE" 2>/dev/null)
    edit_shell_json 'if $prev == "" then del(.bar.id) else .bar.id = $prev end' --arg prev "$previous_bar"
    # A plugin bar needs a fresh shell start to come up complete (see above);
    # the stock bar hot-swaps cleanly.
    [[ -n $previous_bar ]] && restart_shell_after_theme_set
  fi
  omarchy-sgc-gate-toggle off
  command -v omarchy-sgc-lock >/dev/null 2>&1 && omarchy-sgc-lock off >/dev/null 2>&1
fi
