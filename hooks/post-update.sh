#!/bin/bash
# stargate-sg1 extras after an Omarchy update (installed by install.sh, which
# fills in where the extras are): rebuild the SGC lock from the updated stock
# lock, check it still answers (or put Omarchy's lock back), refresh the SGC
# startup cover, remake the SGC login screen's copies of Omarchy's greeter
# while the update's sudo is still valid, and rebuild the SGC bar from the
# updated stock bar. Screens that can't be rebuilt fall back to Omarchy's own;
# the bar stays as it was. A notification says when the login screen or the
# bar couldn't be.
EXTRAS="@EXTRAS@"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/sgc-login/assets"

if [[ ! -x $EXTRAS/login/install-lock.sh ]]; then
  echo "stargate-sg1: the extras aren't at $EXTRAS any more; the SGC bar, lock and login screen weren't rebuilt"
  exit 0
fi

notify() {
  omarchy-notification-send "$@" >/dev/null 2>&1 || true
}

if [[ -d ${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/vwillcox.sgc-lock ]]; then
  "$EXTRAS/login/install-lock.sh" || true
  if [[ $(cat "${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme.name" 2>/dev/null) == "stargate-sg1" ]]; then
    omarchy-sgc-lock on || true
  fi
fi

# The startup cover reads Omarchy's launcher afresh at each login, so it needs
# no rebuild; this re-cuts its pictures from the gate room, in case the lock's
# rebuild above cut that again.
if [[ -d ${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-sgc/cover ]]; then
  "$EXTRAS/login/install-startup-cover.sh" >/dev/null || true
fi

if [[ -d /usr/local/share/omarchy-sgc-login ]]; then
  sudo -n "$EXTRAS/login/install-login-screen.sh" "$CACHE" ||
    {
      echo "stargate-sg1: the SGC login screen wasn't refreshed; run: sudo $EXTRAS/login/install-login-screen.sh $CACHE"
      notify "SGC login screen not refreshed" "Omarchy's own login screen may show until it is reinstalled."
    }
fi

# Last, as it restarts the shell when the bar has changed.
if [[ -d ${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/vwillcox.sgc-bar ]]; then
  "$EXTRAS/tools/install-bar.sh" --after-update ||
    notify "SGC bar not rebuilt" "This Omarchy update changed the stock bar too much; the previous SGC bar stays."
fi
