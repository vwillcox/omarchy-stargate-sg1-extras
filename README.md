# Stargate SG-1 extras for Omarchy

**Works with Omarchy 4.6.** Built for and tested on the Omarchy 4.6 release
(its rebuilt bar and the OWE wallpaper engine); see
[Omarchy 4.6](#omarchy-46) below.

Optional add-ons for the
[Stargate SG-1 Omarchy theme](https://github.com/vwillcox/omarchy-stargate-sg1-theme):
the SGC bar, the gate wallpaper played in step with the bar, and the
scripts that build the theme's wallpapers and sounds. Omarchy themes can't
ship code, so these live here and you install them yourself.

- **SGC bar** (a skinned clone of Omarchy's own bar). It looks like a
  dialing-computer console: cut-corner panels framed in event-horizon blue,
  with amber labels (UPLINK, ASGARD, NAQUADAH, SURFACE…) and Michroma / Share
  Tech Mono lettering.
  - Workspaces are gate chevrons. The focused one glows and engages when it
    locks, and clicking one plays a DHD press.
  - The left cap holds a miniature stargate. Next to the clock is a
    gate-status readout ("ENCODING CHEVRON FOUR", "CHEVRON SEVEN LOCKED",
    "WORMHOLE ESTABLISHED", a blinking red "CLOSING THE IRIS", …) with seven
    chevron pips.
  - Both stay in step with the wallpaper: the bar asks Omarchy's wallpaper
    engine (OWE) for the video's playback position and plays the same
    timeline the loop was rendered from. When OWE pauses the loop (under a
    fullscreen window) the gate holds; with the still or any other
    background showing, the gate rests.
  - Prefer a cleaner look? `omarchy-sgc-bar-labels off` drops the text labels
    and leaves each panel with just its icon; `omarchy-sgc-bar-labels on`
    brings them back. It applies at once.
- **Gate wallpaper, synced.** Applying the theme makes its
  `backgrounds/gate-loop.mp4` the background. OWE plays it, brings it back
  after login and pauses it when a fullscreen window covers it; the bar
  follows that one player.
- **Dial on apply.** The gate dials once (sound) as the theme comes up;
  `omarchy-sgc-dial-sound off` silences it (`on` brings it back). The DHD
  click on a workspace stays.
- **SGC lock screen.** The gate room from the loop, with a dialling console
  over the ramp. Each character you type lights a chevron; Enter dials while
  your password is checked. A right one locks chevron seven, the kawoosh
  plays and the lock lets go; a wrong one won't lock ("CHEVRON SEVEN WILL NOT
  LOCK") and the gate room's alarm lamps flash. It is Omarchy's own lock
  (built from your system's stock lock, its locking and PAM code untouched)
  with the gate room for a face; the unlock just waits for the wormhole, at
  most 4.5 s whatever the picture does. `omarchy-sgc-lock off` puts
  Omarchy's lock back (`on` checks the SGC one answers before using it).
- **SGC login screen** (optional, needs root). The same gate room at boot,
  in place of Omarchy's login screen: dial in to sign in.
- **SGC startup cover.** After login, while the desktop starts, Omarchy
  shows a cover (its logo and a progress bar on black). The extras show the
  gate room instead, where the login screen leaves off: the event horizon
  rippling and the dialling console reporting the trip ("OFFWORLD TRAVEL",
  "WORMHOLE ESTABLISHED", a progress bar). When the desktop is ready, the
  view walks into the event horizon, whites out, and the desktop is there.
  With Hyprland's animations off it simply fades.
- **Build tools** (`tools/`) for the gate video, the still, the bar, the
  sounds, and the lock and login screens.

## The bar in action

Captured from the live bar at 3440×1440 and enlarged; the GIFs play in real
time.

The gate-status readout over one full 53 s loop of the wallpaper, from the
first chevron to the wormhole shutting down:

![Gate-status readout following the wallpaper](screenshots/gate-status.gif)

| Miniature stargate in the left cap, same loop | Workspace chevrons engaging as the focus moves |
|---|---|
| ![Miniature stargate dialing](screenshots/mini-gate.gif) | ![Workspace chevrons](screenshots/workspaces.gif) |

Readout states, top to bottom: encoding, encoding with five chevrons lit,
chevron seven locked, wormhole established, closing the iris, iris closed.

![Six gate-status states](screenshots/gate-states.png)

The whole bar, left to right, with the wormhole established:

![Left: mini gate, workspaces](screenshots/bar-left.png)
![Centre: gate status and clock](screenshots/bar-centre.png)
![Right: system panels](screenshots/bar-right.png)

## Install

Install the theme first. The extras use its video and sounds:

```bash
omarchy theme install https://github.com/vwillcox/omarchy-stargate-sg1-theme
git clone https://github.com/vwillcox/omarchy-stargate-sg1-extras
omarchy-stargate-sg1-extras/install.sh
```

Read `install.sh` before you run it. It's short, and it installs:

| What | Where |
|------|-------|
| SGC bar plugin, built from your own Omarchy's stock bar | `~/.config/omarchy/plugins/vwillcox.sgc-bar/` |
| Theme-set hook: swaps the bar in and out, makes the gate loop the background | `~/.config/omarchy/hooks/theme-set.d/stargate-sg1.sh` |
| SGC lock screen plugin, built from your own Omarchy's stock lock | `~/.config/omarchy/plugins/vwillcox.sgc-lock/` |
| Its gate-room pictures, cut from the theme's video | `~/.cache/sgc-login/assets/` |
| Post-update hook: rebuilds the lock (and refreshes the login screen) | `~/.config/omarchy/hooks/post-update.d/stargate-sg1.sh` |
| `omarchy-sgc-gate-toggle`, `omarchy-sgc-bar-labels`, `omarchy-sgc-dial-sound` and `omarchy-sgc-lock` | `~/.local/bin/` |
| SGC startup cover, its pictures, and its stand-in `omarchy-launch-shell` | `~/.local/share/omarchy-sgc/` |
| The stand-in's place on the session's PATH | `~/.config/uwsm/env.d/60-sgc-cover` |
| Michroma, Share Tech Mono and SGC Console fonts | `~/.local/share/fonts/sgc/` |

If the theme is already active, the script re-applies it so the gate and the
bar come up straight away.

Good to know:

- **Your bar comes back.** Switching to another theme restores whichever bar
  you had before, stock or your own plugin.
- **After an Omarchy update**, re-run `install.sh` to rebuild the bar from
  the updated stock bar (it restarts the shell so the new bar loads). If the
  stock bar has changed too much for the patch to apply, the script installs
  the bundled copy, built from the Omarchy 4.6 bar, and tells you.
- **The still or the loop.** `omarchy-sgc-gate-toggle off` switches the
  background to the still (`1-gate.webp`) and the bar's gate rests;
  `omarchy-sgc-gate-toggle on` brings the loop back. The background switcher
  does the same. Re-applying the theme picks the loop again.
- **The video is 3440×1440** (21:9) at 30 fps. On 16:9 screens it fills the
  screen by trimming the sides; the gate stays centred. OWE decodes it on
  the GPU where it can.
- **Icons sit centred in their panels** whatever your monospace font. The
  widgets draw in SGC Console, Share Tech Mono's letters with the Nerd Font
  icons Omarchy uses, so the shell's icon centring measures them correctly.
  Some monospace fonts (VictorMono Nerd Font, for one) don't measure well, and
  their icons used to ride high in the panels.
- **The readouts are English.** The gate-status lines and panel labels are
  the dialing computer's own words, so they stay as they are in every
  language; the widgets inside the panels follow Omarchy's language as usual.

Requirements: Omarchy 4.6 or later (the installer stops on anything older),
the stargate-sg1 theme, and `pw-play` (PipeWire) for the sounds. `jq` and
`python3` ship with Omarchy.

## Omarchy 4.6

Omarchy 4.6 rebuilt the bar (widget pool, centre sections, drag and drop)
and plays video backgrounds itself through OWE. These extras follow both:

- The SGC bar is patched onto the 4.6 stock bar, so drag and drop, the notch
  layout and every 4.6 widget work inside the console panels. Each widget's
  panel travels with it when you drag it. Workspaces follow 4.6's
  per-monitor blocks of ten.
- The gate sync reads OWE's playback position. The loop has one player, so
  the readout always matches the gate you see.
- Its motion follows the shell's rules (`Style.duration`, so
  `omarchy toggle animations` turns it off, and no ease-in curves), all of
  its text is plain text, and `omarchy plugin validate` passes.

**Upgrading from an earlier release of these extras:** pull and re-run
`install.sh`. It stops the mpvpaper player and its stacking guard that
earlier releases used, replaces the old post-boot hook with a no-op (you can
delete `~/.config/omarchy/hooks/post-boot.d/stargate-sg1.sh`), and leaves
`~/.local/bin/omarchy-video-wallpaper-guard` alone in case another theme's
extras still use it. Nothing here needs `mpvpaper` any more; remove it with
`omarchy pkg drop mpvpaper` if nothing else of yours uses it.

### The login screen

The login screen at boot belongs to the system, so it's a separate step, as
root:

```bash
sudo omarchy-stargate-sg1-extras/login/install-login-screen.sh ~/.cache/sgc-login/assets
```

It installs to `/usr/local/share/omarchy-sgc-login/` and points greetd's
login screen command (`/etc/greetd/config.toml`) at it, from the next boot.
Omarchy's files are only read: its `greeter` and `greeter.lua` are copied
with one line changed in each, and Omarchy's own login screen runs instead
whenever another theme's colours are the login screen's, an Omarchy update
has changed those files (the post-update hook makes fresh copies), or the
gate room fails to load. Running `omarchy-system-login` again (Omarchy's
login settings) also puts Omarchy's login screen back, until you re-run the
command above.

### The startup cover

Omarchy's launcher (`omarchy-launch-shell`) starts the startup cover itself,
so `install.sh` (through `login/install-startup-cover.sh`) puts a stand-in
for that launcher ahead of Omarchy's on the session's PATH. The stand-in
runs Omarchy's own launcher, read fresh at every login, with one line
changed: the cover it starts. Omarchy's cover runs instead whenever
stargate-sg1 isn't the theme, an Omarchy update has changed that line, or
the gate room fails to load. Either way it applies from the next login.
The SGC cover speaks the stock cover's protocol (the same socket, layer and
10-second limit), so the shell can't tell them apart.

## Uninstall

Switch to another theme first (that hands the bar and the lock back), then
delete the files in the table above. `login/install-startup-cover.sh
--uninstall` takes the startup cover away (from the next login). To put
Omarchy's login screen back:

```bash
sudo omarchy-stargate-sg1-extras/login/install-login-screen.sh --uninstall
```

## Rebuilding the theme's media

Everything in the theme is reproducible from `tools/`. You need Blender 5.x
(Cycles; an RTX card renders a frame in about 10 s), Python with `numpy` and
`OpenEXR`, `ffmpeg` and ImageMagick. `THEME` is your clone of the theme
repository.

```bash
python3 tools/sgc_timeline.py          # print the schedule (all timings live here)

# frames: ~1200 unique of 1601 at 3440x1440
blender -b --factory-startup -P tools/sgc_gate.py -- OUT --skip-existing
python3 tools/gate_compose.py OUT "$THEME/backgrounds/gate-loop.mp4"
python3 tools/gate_compose.py OUT --still still.png --still-frame 960
magick still.png -strip -resize '3840>' -quality 82 "$THEME/backgrounds/1-gate.webp"

# bar: re-skin a fresh copy of the stock bar, regenerate the timeline
cp -r /usr/share/omarchy/shell/plugins/bar /tmp/sgc-bar
python3 tools/patch_sgc_bar.py /tmp/sgc-bar
python3 tools/gen_gate_js.py /tmp/sgc-bar/GateTimeline.js

python3 tools/sgc_sounds.py "$THEME/sounds"
python3 tools/build_sgc_font.py         # fonts/SGCConsole-Regular.ttf (needs fontTools)
```

Faster checks: `--scale 25 --samples 24` renders the whole loop in about
7 minutes, `--preview` renders only the motion in Workbench, and
`--look 28.3,40` renders single moments. If you change the timeline,
re-render and regenerate `GateTimeline.js` together so the bar stays in step.

If you fork the theme, keep its repository name ending in
`stargate-sg1-theme`: Omarchy names the theme after the repo, and these
scripts look for `~/.config/omarchy/themes/stargate-sg1`.

## License and credits

MIT licensed; see `LICENSE`. The login screen's `Password.qml`,
`Layouts.qml`, `Lock.qml`, `Eye.qml` and `Keyboard.qml` are Omarchy's
(MIT), copied unchanged so a password types as it does on Omarchy's own.

Fonts: [Michroma](https://fonts.google.com/specimen/Michroma) and
[Share Tech Mono](https://fonts.google.com/specimen/Share+Tech+Mono), both
under the SIL Open Font License (`fonts/`). SGC Console is Share Tech Mono
with icons from JetBrains Mono Nerd Font, also under the OFL
(`fonts/OFL-SGCConsole.txt`).

Stargate SG-1 is a trademark of MGM. This is a non-commercial fan project,
not affiliated with or endorsed by MGM.
