---
title: The map surroundings color is shared by six places and the cliff fade is baked into the wall art
author: MINJUN
date: 2026-12-13
branch: feat/961-outer-dark-vignette
cost: { minutes: 13, tokens: 269200 }
id: l-f7ca9216
scope: repo
status: active
src: agent
touches:
  - docs/design/pixel-art.md
  - icon.png
  - project.godot
  - scenes/combat/art/sources/icons/draw_app_icon.py
  - scenes/combat/art/vignette.gdshader
  - scenes/combat/art/vignette.gdshader.uid
  - scenes/combat/battle.tscn
  - scenes/combat/map.gd
  - scripts/test_draw_app_icon.py
---

## Decided
- The outer dark color #0D0F14 lives in six places that must match: the project clear color, the boot splash background, the app icon background, the turn order scroll end gradient, the vignette shader's `shade` default, and `OUTER_COLOR` in map.gd. A Python test ties the first three together, so changing one means regenerating the icon. `tests/combat_hud_test.gd` ties the clear color to the other three. Menu and preparation screens use the same hex as their own background token, not as the map surroundings.
- The vignette is a full-screen ColorRect placed as the first child of the battle UI CanvasLayer, not a new CanvasLayer. Same-layer ordering is ambiguous; the first child is guaranteed above the map and below every HUD control. It must ignore the mouse or it blocks map clicks.
- The cliff fade is painted into the per-height wall image (cached once per height), so it has no per-frame cost. Only the foundation strip below each tile fades; inner tiles' foundations are hidden by the tile in front, so the fade shows only at map edges and pit rims.

## Tried and ruled out
- A shader on the terrain material: it would need the tile geometry (rise, foundation, diamond slope) duplicated as uniforms. Baking in GDScript reuses the depth value the painter already computes.

## Watch out
- Headless frame timing does not render shaders. Compare frame time before/after in the offscreen Docker runner (llvmpipe) and say it is CPU rendering.

In the code:
- project.godot default_clear_color and boot_splash/bg_color, scenes/combat/art/sources/icons/draw_app_icon.py BACKGROUND, scripts/test_draw_app_icon.py
- scenes/combat/battle.tscn node UI/Vignette, scenes/combat/art/vignette.gdshader
- scenes/combat/map.gd _height_art_for (OUTER_COLOR lerp when depth >= rise)
