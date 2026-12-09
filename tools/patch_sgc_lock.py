#!/usr/bin/env python3
"""Make the SGC lock screen from a clone of omarchy.lock.

The SGC lock is the stock lock service with the gate room for a face: its
LockView.qml is replaced by login/lock/LockView.qml (a drop-in that binds the
same properties), and the shared gate-room QML (login/qml/) goes in beside it.
Service.qml keeps all of its locking and PAM code; the patch only makes a
right password (or finger) wait for the wormhole before the lock lets go:

  - sgcBeginUnlock() takes the place of finishUnlock() where PAM succeeds, and
    marks the lock as unlocking, which the view shows as chevron seven
    locking and the kawoosh;
  - the view's dialComplete, or a 4.5 s deadline whatever the view does, calls
    sgcEndUnlock(), which is the stock finishUnlock();
  - the field takes no more input while it unlocks, and every reset of the
    lock's state (a new lock, an unlock from elsewhere) clears it.

The session stays locked the whole time: this only adds a delay before the
stock unlock. Every edit is checked before anything is written, and every
property the service binds on a LockView must exist on the new view, so a
stock lock that has moved on fails loudly instead of producing a broken
clone (install.sh then keeps the stock lock).

Usage: patch_sgc_lock.py PLUGIN_DIR LOGIN_DIR
  PLUGIN_DIR holds a fresh copy of /usr/share/omarchy/shell/plugins/lock;
  LOGIN_DIR is this repo's login/ folder.
"""
import json
import os
import re
import shutil
import sys

DIR, LOGIN = sys.argv[1], sys.argv[2]
SERVICE = os.path.join(DIR, "Service.qml")
VIEW = os.path.join(LOGIN, "lock", "LockView.qml")
src = open(SERVICE).read()


def fail(msg):
    sys.exit("patch_sgc_lock: " + msg)


def sub(old, new, count=1):
    global src
    n = src.count(old)
    if n != count:
        fail("expected %d match(es), found %d for:\n%s" % (count, n, old))
    src = src.replace(old, new)


# ------------------------------------------------------------- the unlock
sub('''  function finishUnlock() {
''', '''  // vwillcox.sgc-lock: a right password locks chevron seven and opens the
  // wormhole before the lock lets go. The view's dialComplete ends it, or the
  // deadline does whatever the view does, so a broken picture can delay the
  // unlock by seconds at most and never keeps the lock shut. The session
  // stays locked throughout: this only waits before the stock unlock.
  property bool sgcUnlocking: false

  function sgcBeginUnlock() {
    if (!root.currentlyLocked()) return
    if (sgcUnlocking) return
    sgcUnlocking = true
    sgcUnlockDeadline.restart()
    logEvent("sgc-dialling")
  }

  function sgcEndUnlock() {
    if (!sgcUnlocking) return
    sgcUnlocking = false
    sgcUnlockDeadline.stop()
    finishUnlock()
  }

  Timer {
    id: sgcUnlockDeadline
    interval: 4500
    onTriggered: root.sgcEndUnlock()
  }

  function finishUnlock() {
''')

# Every reset of the lock's state (a new lock, an unlock from elsewhere, the
# stock unlock itself) clears the dialling.
sub('''  function resetAuthenticationState() {
''', '''  function resetAuthenticationState() {
    sgcUnlocking = false
    sgcUnlockDeadline.stop()
''')

# PAM accepted the password: dial instead of unlocking at once.
sub('''      if (result === PamResult.Success) {
        root.authenticatingPassword = false
        root.pendingPassword = ""
        root.finishUnlock()
''', '''      if (result === PamResult.Success) {
        root.authenticatingPassword = false
        root.pendingPassword = ""
        root.sgcBeginUnlock()
''')

# And a finger.
sub('''      if (fingerprintUnreachedStreak > 0) logEvent("fingerprint-recovered: streak=" + fingerprintUnreachedStreak)
      finishUnlock()
''', '''      if (fingerprintUnreachedStreak > 0) logEvent("fingerprint-recovered: streak=" + fingerprintUnreachedStreak)
      sgcBeginUnlock()
''')

# The lock surface's view: no input while unlocking, shown the unlock, and the
# one that ends it. (The preview's view has inputEnabled: false.)
sub('''        inputEnabled: root.lockRequested
''', '''        inputEnabled: root.lockRequested && !root.sgcUnlocking
        unlocking: root.sgcUnlocking
''')
sub('''        onWakeRequested: root.runWake()
''', '''        onWakeRequested: root.runWake()
        onDialComplete: root.sgcEndUnlock()
''')

# `omarchy-shell lock status` names the clone, so a check can tell it from the
# stock lock (omarchy-sgc-lock does).
sub('''        lastEventAt: root.lastEventAt
      })
''', '''        lastEventAt: root.lastEventAt,
        sgcLock: true
      })
''')

if src.count("finishUnlock()") != 2:   # its definition and sgcEndUnlock's call
    fail("finishUnlock() is called from somewhere this patch doesn't know: %d uses" % src.count("finishUnlock()"))

# ------------------------------------------- the view binds what it offers
view = open(VIEW).read()
offered = set(re.findall(r"^\s*(?:readonly\s+)?property\s+\S+\s+(\w+)", view, re.M))
offered |= {"on" + s[0].upper() + s[1:] for s in re.findall(r"^\s*signal\s+(\w+)", view, re.M)}
offered |= {"id", "anchors.fill", "anchors", "width", "height", "visible", "opacity", "objectName"}
for block in re.findall(r"^(\s*)LockView \{\n(.*?)^\1\}", src, re.M | re.S):
    for line in block[1].splitlines():
        # Its own declarations and anything nested deeper are the block's own.
        if re.match(r"\s*(?:readonly\s+)?property\s", line) or line.startswith(block[0] + "   "):
            continue
        m = re.match(r"\s*([\w.]+)\s*:", line)
        if not m:
            continue
        name = m.group(1)
        if name not in offered:
            fail("the service binds LockView.%s, which the SGC view doesn't have" % name)
if len(re.findall(r"^\s*LockView \{", src, re.M)) != 2:
    fail("expected two LockView blocks (lock surface and preview)")

src = src.replace('import "FingerprintModel.js" as FingerprintModel\n',
                  'import "FingerprintModel.js" as FingerprintModel\n\n'
                  '// SGC lock screen: omarchy.lock with the gate room for a face. Generated by\n'
                  '// omarchy-stargate-sg1-extras/tools/patch_sgc_lock.py; see its notes.\n', 1)
open(SERVICE, "w").write(src)

# ------------------------------------------------------------ the view
shutil.copy(VIEW, os.path.join(DIR, "LockView.qml"))
for name in sorted(os.listdir(os.path.join(LOGIN, "qml"))):
    if name.endswith(".qml"):
        shutil.copy(os.path.join(LOGIN, "qml", name), os.path.join(DIR, name))

man_path = os.path.join(DIR, "manifest.json")
man = json.load(open(man_path))
if man.get("id") != "omarchy.lock":
    fail("PLUGIN_DIR isn't a copy of omarchy.lock (id %r)" % man.get("id"))
man.update({
    "id": "vwillcox.sgc-lock",
    "name": "SGC Lock Screen",
    "author": "vwillcox",
    "description": "Stargate Command lock screen: dial the gate to unlock (stargate-sg1 theme)",
})
# clonedFrom routes the lock's IPC (omarchy-shell lock ...) to this clone and
# swaps the stock lock out while it is enabled.
man.setdefault("omarchy", {})["clonedFrom"] = "omarchy.lock"
with open(man_path, "w") as fh:
    json.dump(man, fh, indent=2)
    fh.write("\n")
print("patched", SERVICE)
