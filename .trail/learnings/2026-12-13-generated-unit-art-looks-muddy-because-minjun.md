---
title: "Generated unit art looks muddy because the source has no pixel grid, not because of color count"
author: MINJUN
date: 2026-12-13
branch: docs/sync-art-hud-docs
cost: { minutes: 79, tokens: 1082615 }
id: l-f2d7295b
scope: repo
status: active
src: agent
touches:
  - THIRD_PARTY_NOTICES.md
  - docs/design/combat/combat-ui.md
  - docs/design/combat/combat.md
  - docs/design/pixel-art.md
  - scenes/combat/art/sources/normalize_units.py
  - scenes/combat/art/sources/unit_generation.json
  - project.godot
  - tests/layout_qa.gd
---

## Decided
- Unit, terrain and prop art must follow one pixel density, one master palette and one outline rule. The fix is tracked in issue #959.
- Before converting everything, compare 32px drawn at 1x with 64px drawn at 0.5x on 2–3 units. Apply palette quantize and a 1px outline to both. Issue #194 chose 64px at 0.5x for readability, so the owner picks.
- Keep the current world density (64 px art drawn at 0.5). At the 1280x720 integer stretch this is already one art texel per window pixel. The owner chose it in #194 for readability.
- Treat palette, outline and automatic checks as guards on new art, not as the fix for old art.
- Codex image_generation "pixel art" looks blocky but has no single block size, even when the prompt asks for a 32x32 grid of uniform blocks. Do not grid-snap it.
- Resample the generated image straight to the final content height: majority colour per cell, at most 16 colours, orphan-pixel cleanup, then recolour the silhouette edge as a 1-px #090B0E outline (no silhouette growth). At the current world density (64 px frame at scale 0.5) this gave a clearly crisper warrior than the old Nano Banana frames.

## Tried and ruled out
- Counting colors does not explain the drop in quality. Old and new frames both have about 800–1300 colors.
- An isolated-pixel metric gave about 100% for both old and new frames, so it is useless.
- Do not flatten alpha to RGB before you measure runs. Transparent pixels turn black, and the background runs hide the sprite.
- Halving all world art to one texel per logical pixel (box downscale, 32-color palette, 1 px outline). Thin features vanish: spider legs turn into blobs, faces disappear. The floor tile edges turn into a visible grid.
- Keeping the density and adding only a master palette plus a 1 px outline. The result looks almost the same as before, only darker. Spiderlings and greens lose color.
- Using itch.io packs (Pixelwright, Gridwright). Their style is bright, about 2 heads tall, and clashes with the dark tone. They offer one spider size. Their licenses forbid raw files in a public repo. The "consistent" packs are code-drawn, not hand-made.
- Grid snapping: the edge-period search locked onto a multiple of the real cells (39 px for the warrior) and wrecked colours; the robot had no period at all. Run-length histograms fall off smoothly with no peak.
- 1x density (about 28 logical px tall, 2x2 window px per cell): the same sources resampled to 1x lose the face, spider legs and robot details, and the chunky cells clash with the map, which stays at the current density.

## Watch out
- Generated sources have 93–100% single-pixel runs inside the sprite, so they have no pixel grid. A 4–7x Nearest downscale then drops the outlines, and the new frames come out at 5–6 heads (the old frames had dark outlines at about 3 heads).
- Code-drawn icons and effects already follow the rule (2–12 colors, `#090B0E` outline). Only the generated art is off.

Code before #959:
- scenes/combat/art/sources/normalize_units.py used an alpha >= 128 crop, a per-unit box and Nearest, with no quantization or outline.

References:
- scenes/combat/art/sources/unit_generation.json (generator per unit)
- Measure with: uv run -q --with pillow python3 -I <script>, and use an alpha >= 128 mask
- Adding an outline grows a prop's silhouette. The occlusion fade in the map can then trigger and turn the cottage see-through.
- The first capture after a fresh `--import` can fail the camera checks. Run the capture again.

In the code: scale 0.5 lives in unit.gd:686, map.gd:700 and :811, hit_effects.gd:39, dice_roll_view.gd:55, title_backdrop.gd:39. project.godot uses viewport 640x360, canvas_items, integer stretch, window 1280x720. tests/layout_qa.gd --capture-dir=<dir> takes the first combat screen.
- The single-pixel-run and colour-count metrics pass for any image after quantize + orphan cleanup. They are guards, not proof; always look at an in-engine capture.
- 16-colour quantize can drop small accent colours (the robot's amber visor). Pin accent colours if needed.
- Only one idle frame per unit was tested. Frame-to-frame consistency of a 12-frame sheet is untested.

- Experiment scripts (scratch, not committed): cmpbin/down.py (resample), cmpbin/metric.py, cmpbin/place.py. Codex call: `codex exec --skip-git-repo-check --dangerously-bypass-approvals-and-sandbox -C <dir> "<prompt>"`; images land in ~/.codex/generated_images/.
