---
title: "Set the combat log's minimum height before moving its edges, or a folded log keeps its old size"
author: MINJUN
date: 2026-12-13
branch: feat/962-combat-log-rounds
cost: { minutes: 35, tokens: 286233 }
id: l-f3da2fdf
scope: repo
status: active
src: agent
touches:
  - scenes/combat/turn_hud.gd
  - tests/combat_hud_test.gd
  - tests/pause_test.gd
  - docs/design/combat/combat-ui.md
  - docs/design/combat/combat.md
  - tests/ui_theme_test.gd
  - tests/qa_962_log_capture.gd
---

## Decided
- When the combat log changes height, change the text box's minimum size first, then set the panel edges, then reset its size.
- Make the log height a whole number of text lines (font height 13 in the log font) so the top line is never cut in half when it scrolls to the bottom.

## Tried and ruled out
- Setting the panel edges first and the minimum size after. When the log folds, Godot clamps the panel to the old, taller minimum, then the reset shrinks it from the bottom. The folded log ended up in the wrong place (bottom edge 45 px too high) until the next layout pass. A HUD camera test caught it only because it compared positions.

## Watch out
- The folded log hides its scroll bar with alpha 0; the bar still takes width, so text wraps a little narrower than in the open log.
- The open log's top edge is fixed just below the open unit card (y 220 at 640×360). Making it taller overlaps the open unit card.

In the code: scenes/combat/turn_hud.gd `_refresh_log_position` (min size → offsets → reset_size), `_log_line_height`, `LOG_COLLAPSED_LINES`, `LOG_EXPANDED_TOP`.
