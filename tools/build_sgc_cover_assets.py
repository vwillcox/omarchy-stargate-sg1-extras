#!/usr/bin/env python3
"""Cut the SGC startup cover's pictures from the gate-room assets.

Usage: build_sgc_cover_assets.py ASSETS OUT

ASSETS is the folder tools/build_sgc_login_assets.py made (scene.json,
gate-open.webp, gate-idle.webp). OUT gets:

  gate-open.webp  the gate room with the event horizon up (copied as is)
  puddle.webp     the event horizon alone, a disc with a soft edge, which the
                  cover turns slowly over the still so the water moves
  front.webp      the still's lower part of that square, fading in below the
                  middle, laid back over the turning water so the ramp's
                  railings stay in front of it
  scene.json      the plate's size and the gate's centre, plus "horizon": the
                  event horizon's centre and radius on the plate

The horizon's edge is where the open gate stops differing from the idle one:
the first ring, going out from the centre, whose mean difference drops below
half of the strongest ring inside it.
"""
import json
import os
import shutil
import subprocess
import sys

import numpy as np


def load(path, width, height):
    raw = subprocess.run(["magick", path, "-depth", "8", "rgb:-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(height, width, 3).astype(np.float32)


def save_rgba(rgb, alpha, path):
    size_y, size_x = alpha.shape
    rgba = np.dstack([rgb, alpha * 255.0]).round().astype(np.uint8)
    subprocess.run(["magick", "-size", f"{size_x}x{size_y}", "-depth", "8", "rgba:-", "-quality", "88", path],
                   input=rgba.tobytes(), check=True)


def horizon_radius(opened, idle, cx, cy, ring_radius):
    diff = np.abs(opened - idle).sum(axis=2)
    h, w = diff.shape
    yy, xx = np.mgrid[0:h, 0:w]
    dist = np.hypot(xx - cx, yy - cy)
    best = 0.0
    for r in range(int(ring_radius * 0.4), int(ring_radius), 4):
        ring = (dist >= r) & (dist < r + 4)
        if not ring.any():
            continue
        level = float(diff[ring].mean())
        best = max(best, level)
        if best > 60 and level < best / 2:
            return r
    # No clear edge: the event horizon fills about three quarters of the ring.
    return ring_radius * 0.74


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, out = sys.argv[1], sys.argv[2]
    with open(os.path.join(src, "scene.json")) as f:
        scene = json.load(f)
    width, height = scene["width"], scene["height"]
    gate = scene["gate"]
    opened = load(os.path.join(src, "gate-open.webp"), width, height)
    idle = load(os.path.join(src, "gate-idle.webp"), width, height)
    radius = horizon_radius(opened, idle, gate["x"], gate["y"], gate["radius"])

    os.makedirs(out, exist_ok=True)
    shutil.copyfile(os.path.join(src, "gate-open.webp"), os.path.join(out, "gate-open.webp"))

    # The disc, a little inside the edge so no ring of the gate turns with it,
    # fading out over its last eighth.
    r = int(round(radius * 0.97))
    x0, y0 = int(round(gate["x"])) - r, int(round(gate["y"])) - r
    size = 2 * r
    crop = np.zeros((size, size, 3), np.float32)
    sx0, sy0 = max(0, x0), max(0, y0)
    sx1, sy1 = min(width, x0 + size), min(height, y0 + size)
    crop[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] = opened[sy0:sy1, sx0:sx1]
    yy, xx = np.mgrid[0:size, 0:size]
    dist = np.hypot(xx + 0.5 - r, yy + 0.5 - r) / r
    alpha = np.clip((1.0 - dist) / 0.125, 0.0, 1.0)
    save_rgba(crop, alpha, os.path.join(out, "puddle.webp"))

    # The ramp's railings stand in front of the event horizon's lower part
    # (lit blue by it, so no colour tells them from the water). The still's
    # own lower part goes back over the turning water, fading in below the
    # middle, so the railings stay in front and the water there stays put.
    below = (yy + 0.5 - r) / r
    front = np.clip((below - 0.40) / 0.18, 0.0, 1.0)
    save_rgba(crop, front, os.path.join(out, "front.webp"))

    cover = {
        "width": width,
        "height": height,
        "gate": gate,
        "horizon": {"x": round(x0 + r, 1), "y": round(y0 + r, 1), "radius": r, "edge": round(float(radius), 1)},
    }
    with open(os.path.join(out, "scene.json"), "w") as f:
        json.dump(cover, f, indent=1)
    print("event horizon radius %.0f (disc %d) at %d,%d" % (radius, r, x0 + r, y0 + r))


if __name__ == "__main__":
    main()
