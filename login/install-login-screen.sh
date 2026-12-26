#!/bin/bash
# Install the SGC login screen: the gate room at boot, dial to sign in. Needs
# root (sudo or pkexec).
#
#   install-login-screen.sh ASSETS_DIR   install, or refresh after an update
#   install-login-screen.sh --uninstall  put Omarchy's login screen back
#
# ASSETS_DIR holds the gate-room pictures (install-lock.sh cuts them into
# ~/.cache/sgc-login/assets). Everything goes in /usr/local/share/
# omarchy-sgc-login; Omarchy's own files are only read.
#
# How it hooks in: greetd's login screen command (/etc/greetd/config.toml,
# which omarchy-system-login writes) is pointed at this folder's `greeter`,
# a copy of Omarchy's default/splash/greeter whose Hyprland config
# (greeter.lua, a copy of Omarchy's) starts `start-ui` instead of Quickshell
# directly. Both copies are made here from the installed files, one line
# changed in each, checked. Omarchy's own login screen runs instead whenever:
#   - the login screen's colours aren't stargate-sg1's (another theme is set);
#   - Omarchy's greeter or greeter.lua has changed since the copies were made
#     (re-run this, or let the post-update hook, to catch up);
#   - Omarchy's login screen no longer starts the session as this one does;
#   - the SGC login screen fails to load (start-ui falls back).
# Running omarchy-system-login again rewrites greetd's configuration and so
# also puts Omarchy's login screen back, until this runs again. It takes
# effect when greetd next starts: at the next boot.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(dirname "$HERE")"
DEST=/usr/local/share/omarchy-sgc-login
SPLASH=/usr/share/omarchy/default/splash
CONFIG=/etc/greetd/config.toml

fail() {
  echo "SGC login screen: $*" >&2
  exit 1
}

((EUID == 0)) || fail "run this as root (sudo)"
[[ -f $CONFIG ]] || fail "no greetd configuration at $CONFIG"

# The login screen command, from greetd's configuration as
# omarchy-system-login writes it.
point_greetd_at() {
  local from=$1 to=$2
  python3 -I -B - "$CONFIG" "$from" "$to" <<'EOF'
import os, re, sys
path, frm, to = sys.argv[1:]
text = open(path).read()
pat = re.compile(r'^(command = ")' + re.escape(frm) + r'((?: [a-z_][a-z0-9_-]*[$]?)?")$', re.M)
matches = pat.findall(text)
if not matches:
    if re.search(r'^command = "' + re.escape(to) + r'[ "]', text, re.M):
        sys.exit(0)  # already so
    sys.exit("greetd's login screen command isn't one this knows: " + path)
if len(matches) != 1:
    sys.exit("more than one login screen command in " + path)
new = pat.sub(lambda m: m.group(1) + to + m.group(2), text)
tmp = path + ".sgc-new"
with open(tmp, "w") as f:
    f.write(new)
os.chmod(tmp, 0o644)
os.replace(tmp, path)
EOF
}

if [[ ${1:-} == "--uninstall" ]]; then
  point_greetd_at "$DEST/greeter" "$SPLASH/greeter"
  rm -rf "$DEST" "$DEST.new" "$DEST.old"
  echo "SGC login screen removed: Omarchy's login screen from the next boot."
  exit 0
fi

ASSETS=${1:-}
[[ -n $ASSETS && -f $ASSETS/scene.json ]] || fail "usage: $0 ASSETS_DIR (holding scene.json and the pictures)"

stage=$DEST.new
rm -rf "$stage"
mkdir -p "$stage/ui"
trap 'rm -rf "$stage"' EXIT

# The copies of Omarchy's greeter and greeter.lua, one line changed in each.
python3 -I -B - "$SPLASH" "$stage" "$DEST" <<'EOF'
import re, sys
splash, stage, dest = sys.argv[1:]

# Any environment settings Omarchy puts before quickshell (4.6.3 added
# QT_QPA_PLATFORM=wayland) are kept, for start-ui to pass on.
text = open(f"{splash}/greeter.lua").read()
pat = re.compile(
    r'''(hl\.exec_cmd\("(?:[A-Z_][A-Z0-9_]*=[A-Za-z0-9_.:,/-]* )*)'''
    + re.escape("quickshell --path /usr/share/omarchy/default/splash/ui/greeter.qml; hyprctl dispatch 'hl.dsp.exit()'\")"))
text, n = pat.subn(
    lambda m: m.group(1) + f"{dest}/start-ui; hyprctl dispatch 'hl.dsp.exit()'\")", text)
if n != 1:
    sys.exit("Omarchy's greeter.lua has changed: the line this replaces isn't there once")
with open(f"{stage}/greeter.lua", "w") as f:
    f.write(text)

text = open(f"{splash}/greeter").read()
if not text.startswith("#!/bin/bash\n"):
    sys.exit("Omarchy's greeter has changed: no bash shebang")
preamble = f'''#!/bin/bash
# The SGC login screen's greeter (omarchy-stargate-sg1-extras, made by
# login/install-login-screen.sh from Omarchy's default/splash/greeter): the
# same, but for the Hyprland config it runs, whose start-ui starts the gate
# room. Omarchy's own runs instead unless use-sgc says this one can.
if ! {dest}/use-sgc; then
  exec {splash}/greeter "$@"
fi
'''
text = preamble + text[len("#!/bin/bash\n"):]
old = "Hyprland --config /usr/share/omarchy/default/splash/greeter.lua"
if text.count(old) != 1:
    sys.exit("Omarchy's greeter has changed: it doesn't start Hyprland with greeter.lua once")
with open(f"{stage}/greeter", "w") as f:
    f.write(text.replace(old, f"Hyprland --config {dest}/greeter.lua"))
EOF

cat >"$stage/use-sgc" <<EOF
#!/bin/bash
# Whether the login screen may be the SGC one (see install-login-screen.sh):
# the stargate-sg1 colours are the login screen's, Omarchy's greeter files are
# the ones the copies here were made from, and its login screen still starts
# the session as this one does.
colors=/var/lib/omarchy/login/colors
grep -qx 'background=#070b10' \$colors 2>/dev/null && grep -qx 'accent=#3fa0ff' \$colors 2>/dev/null || exit 1
sha256sum --quiet --check $DEST/stock.sha256 >/dev/null 2>&1 || exit 1
grep -qF 'Greetd.launch(root.session, [], true)' $SPLASH/ui/greeter.qml || exit 1
grep -qF '"$SPLASH/login-session"' $SPLASH/ui/greeter.qml || exit 1
[[ -x $SPLASH/login-session && -f $DEST/ui/greeter.qml && -f $DEST/assets/scene.json ]]
EOF

cat >"$stage/start-ui" <<EOF
#!/bin/bash
# The login screen's Quickshell, as greeter.lua starts it: the gate room, or
# Omarchy's own login screen if it fails to load (Quickshell exits at once
# with an error then).
quickshell --path $DEST/ui/greeter.qml && exit 0
echo "SGC login screen failed (exit \$?); Omarchy's login screen instead" >&2
exec quickshell --path $SPLASH/ui/greeter.qml
EOF

cp "$HERE"/greeter/*.qml "$HERE"/qml/*.qml "$stage/ui/"
cp -r "$ASSETS" "$stage/assets"
mkdir -p "$stage/fonts"
cp "$REPO/fonts/Michroma-Regular.ttf" "$REPO/fonts/OFL-Michroma.txt" \
  "$REPO/fonts/ShareTechMono-Regular.ttf" "$REPO/fonts/OFL-ShareTechMono.txt" "$stage/fonts/"
(cd "$SPLASH" && sha256sum "$SPLASH/greeter" "$SPLASH/greeter.lua") >"$stage/stock.sha256"

chown -R root:root "$stage"
find "$stage" -type d -exec chmod 755 {} +
find "$stage" -type f -exec chmod 644 {} +
chmod 755 "$stage/greeter" "$stage/use-sgc" "$stage/start-ui"
bash -n "$stage/greeter" && bash -n "$stage/use-sgc" && bash -n "$stage/start-ui" || fail "a generated script doesn't parse"

rm -rf "$DEST.old"
[[ -d $DEST ]] && mv "$DEST" "$DEST.old"
mv "$stage" "$DEST"
rm -rf "$DEST.old"
trap - EXIT

point_greetd_at "$SPLASH/greeter" "$DEST/greeter"
if "$DEST/use-sgc"; then
  echo "SGC login screen installed: the gate room from the next boot."
else
  echo "SGC login screen installed; it shows while the stargate-sg1 theme is set (Omarchy's otherwise)."
fi
