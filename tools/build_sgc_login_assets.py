#!/usr/bin/env python3
"""Pictures for the SGC lock screen and login screen, cut from the theme's
gate loop (backgrounds/gate-loop.mp4, rendered by sgc_gate.py on the timeline
in sgc_timeline.py):

  gate-idle.webp     the gate room before dialling: chevrons dark, no wormhole
  chevron-N.webp     chevron N (1-7) lit, a soft round cut of the frame after
                     chevron seven locks, laid over gate-idle where it sits
  kawoosh.mp4        from just after chevron seven locks until the event
                     horizon settles, its first frame matching gate-idle with
                     every chevron lit
  gate-open.webp     the clip's last moment, held once it has played (a
                     video output goes black at its end)
  scene.json         where the cuts sit, the red alarm lamps, the clip's times

The loop's camera never moves and its glyph ring ends a dial where it started,
so the idle frame and the locked frame differ only in light: the cuts line up
with the background pixel for pixel. The chevrons are found in the video, not
assumed, so a re-rendered loop still lines up.

Usage: build_sgc_login_assets.py VIDEO OUT_DIR [--preview PNG]
"""
import argparse
import json
import os
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sgc_timeline as TL  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("video")
ap.add_argument("out")
ap.add_argument("--preview", help="also write idle + every chevron, to check the cuts line up")
A = ap.parse_args()

T_IDLE = 0.5                          # dark gate, before the ring first moves
T_LIT = TL.DIAL_END + 0.12            # chevron seven down, before the vortex
CLIP_START = TL.DIAL_END + 0.08
CLIP_END = TL.T_PUDDLE + 0.45         # the puddle has settled
CUT = 300                             # a chevron's cut, square
GLOW_IN, GLOW_OUT = 95, 150           # fully lit inside, faded out by
DIALLING = (1, 2, 3, 4, 5, 6, 7)      # chevrons a seven-symbol address locks
HOLD_EARLY = 0.14                     # the player stops this long before the end


def probe_size(path):
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0",
         "-show_entries", "stream=width,height", "-of", "csv=p=0", path],
        capture_output=True, text=True, check=True).stdout.strip()
    w, h = out.split(",")[:2]
    return int(w), int(h)


W, H = probe_size(A.video)


def frame(t):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-ss", "%.3f" % t, "-i", A.video, "-frames:v", "1",
         "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        capture_output=True, check=True).stdout
    if len(raw) != W * H * 3:
        sys.exit("build_sgc_login_assets: no frame at %.2fs in %s" % (t, A.video))
    return np.frombuffer(raw, np.uint8).reshape(H, W, 3)


def write_image(pixels, path, alpha=False):
    h, w = pixels.shape[:2]
    fmt = "rgba" if alpha else "rgb"
    cmd = ["magick", "-size", "%dx%d" % (w, h), "-depth", "8", "%s:-" % fmt,
           "-quality", "90"]
    if alpha:
        cmd += ["-define", "webp:alpha-quality=100"]
    subprocess.run(cmd + [path], input=np.ascontiguousarray(pixels).tobytes(), check=True)


def chevrons(idle, lit):
    """Each dialling chevron's centre, from where the light changed most.
    The chevrons sit on a circle round the gate's centre at the angles the
    timeline gives them; fit that circle, then take each one's glow."""
    glow = (lit.astype(np.int16) - idle.astype(np.int16)).max(axis=2) > 120
    ys, xs = np.nonzero(glow)
    if len(xs) < 20000:
        sys.exit("build_sgc_login_assets: no lit chevrons at %.2fs; is this the gate loop?" % T_LIT)
    cx, cy = xs.mean(), ys.mean()
    radius = 0.0
    for _ in range(6):
        r = np.hypot(xs - cx, ys - cy)
        keep = (r > 0.5 * max(radius, 400)) & (r < 1.4 * max(radius, 450))
        ang = np.degrees(np.arctan2(xs[keep] - cx, -(ys[keep] - cy))) % 360
        found = {}
        for n in DIALLING:
            a0 = TL.CHEVRON_ANGLES[n]
            sel = np.minimum(np.abs(ang - a0), 360 - np.abs(ang - a0)) < 14
            if sel.sum() < 2000:
                sys.exit("build_sgc_login_assets: chevron %d isn't lit in the frame" % n)
            found[n] = (xs[keep][sel].mean(), ys[keep][sel].mean())
        pts = np.array(list(found.values()))
        m = np.column_stack([2 * pts[:, 0], 2 * pts[:, 1], np.ones(len(pts))])
        sol = np.linalg.lstsq(m, (pts ** 2).sum(axis=1), rcond=None)[0]
        cx, cy = sol[0], sol[1]
        radius = float(np.sqrt(sol[2] + cx * cx + cy * cy))
    return (float(cx), float(cy), radius), found


def lamps(idle, gate):
    """The two red alarm lamps either side of the gate, at chevron height."""
    cx, cy, radius = gate
    red = (idle[..., 0] > 170) & (idle[..., 1] < 110) & (idle[..., 2] < 110)
    out = []
    for side in (-1, 1):
        x0 = int(cx + side * radius * 0.95)
        x1 = int(cx + side * radius * 1.55)
        x0, x1 = sorted((max(0, x0), min(W, x1)))
        y0, y1 = int(cy - radius * 0.9), int(cy - radius * 0.2)
        ys, xs = np.nonzero(red[y0:y1, x0:x1])
        if len(xs) < 30:
            continue
        out.append({"x": round(float(xs.mean()) + x0), "y": round(float(ys.mean()) + y0),
                    "radius": round(float(max(np.ptp(xs), np.ptp(ys))) / 2 + 2)})
    return out


os.makedirs(A.out, exist_ok=True)
idle, lit = frame(T_IDLE), frame(T_LIT)
gate, found = chevrons(idle, lit)

yy, xx = np.mgrid[0:CUT, 0:CUT]
d = np.hypot(xx - (CUT - 1) / 2, yy - (CUT - 1) / 2)
fade = np.clip((GLOW_OUT - d) / (GLOW_OUT - GLOW_IN), 0, 1)
fade = fade * fade * (3 - 2 * fade)
alpha = (fade * 255).round().astype(np.uint8)

scene = {
    "width": W, "height": H,
    "gate": {"x": round(gate[0], 1), "y": round(gate[1], 1), "radius": round(gate[2], 1)},
    "chevrons": [],
    "lamps": lamps(idle, gate),
    "kawoosh": {
        "source": "kawoosh.mp4",
        "hold": "gate-open.webp",
        "durationMs": round((CLIP_END - CLIP_START) * 1000),
        # the vortex leaves the gate, and the puddle is calm again
        "vortexMs": round((TL.T_KAWOOSH - CLIP_START) * 1000),
        "settledMs": round((TL.T_PUDDLE - CLIP_START) * 1000),
    },
}

composite = idle.astype(np.float32).copy()
for n in DIALLING:
    x = int(round(found[n][0] - CUT / 2))
    y = int(round(found[n][1] - CUT / 2))
    x, y = min(max(x, 0), W - CUT), min(max(y, 0), H - CUT)
    cut = np.dstack([lit[y:y + CUT, x:x + CUT], alpha])
    write_image(cut, os.path.join(A.out, "chevron-%d.webp" % n), alpha=True)
    a = fade[..., None]
    composite[y:y + CUT, x:x + CUT] = lit[y:y + CUT, x:x + CUT] * a + composite[y:y + CUT, x:x + CUT] * (1 - a)
    scene["chevrons"].append({"n": n, "x": x, "y": y, "size": CUT,
                              "angle": TL.CHEVRON_ANGLES[n]})

write_image(idle, os.path.join(A.out, "gate-idle.webp"))
write_image(frame(CLIP_END - HOLD_EARLY), os.path.join(A.out, "gate-open.webp"))

subprocess.run(
    ["ffmpeg", "-v", "error", "-y", "-ss", "%.3f" % CLIP_START, "-i", A.video,
     "-t", "%.3f" % (CLIP_END - CLIP_START), "-an",
     "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p",
     "-movflags", "+faststart", os.path.join(A.out, "kawoosh.mp4")],
    check=True)

with open(os.path.join(A.out, "scene.json"), "w") as f:
    json.dump(scene, f, indent=1)
    f.write("\n")

# How close idle + the cuts come to the real locked frame, near the chevrons.
near = np.zeros((H, W), bool)
for c in scene["chevrons"]:
    near[c["y"]:c["y"] + CUT, c["x"]:c["x"] + CUT] = True
err = np.abs(composite - lit.astype(np.float32)).max(axis=2)
print("gate centre %.0f,%.0f radius %.0f; %d lamps; chevron cuts within %.1f levels of the lit frame (mean)"
      % (gate[0], gate[1], gate[2], len(scene["lamps"]), err[near].mean()))
if A.preview:
    write_image(composite.round().clip(0, 255).astype(np.uint8), A.preview)
