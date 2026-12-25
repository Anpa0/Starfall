# Skydive UI — measured from the real app (MacBook Air, 2026-12-25)

Captured live from `~/.codex/skydive/Skydive.app` on the MacBook Air (macOS 27.2.1, 13.6" display).
Screenshots: `reference/shots/` (screen-full.png, window-26815.png, window-26816.png).

## Display

- Physical resolution: **2940 × 1912 px @2x** → logical **1470 × 956 pt**.
- Dark menu bar, dark mode.

## Launch state (freshly opened, before any instruction typed)

The app immediately shows a **status capsule at top center**, just below the menu bar, with text
**"Starting voice..."** and a **ragged spinner (8-spoke asterisk-like)** on the right.
Text is light gray, left-aligned, pill is near-black/dark charcoal with fully rounded ends (capsule);
spinner sits inside the right end of the capsule.

### Window #1 — status capsule window

| Property | Value |
|---|---|
| Size | **397 × 169 pt** |
| Position | x=537, y=0 (top edge of screen, horizontally centered) |
| Layer | 104 (floating, above normal windows) |
| AX title | (empty) |
| Content | dark capsule, approx **235 × 30 pt** logical, at y ≈ 45–75 pt below screen top, centered |

The window is much larger than the visible capsule (~81 pt side margins, ~45 pt top, ~94 pt bottom),
leaving room for capsule expansion/animation (e.g. listening/voice states, speech text).
Screenshot: `reference/shots/window-26815.png` (397×169).

### Window #2 — companion/glass window

| Property | Value |
|---|---|
| Size | **509 × 150 pt** |
| Position | x=481, y=5 (top edge, horizontally centered) |
| Layer | 104 |
| AX title | (empty) |
| Content | captured as fully blank white at this moment (transparent/idle) |

Same center x as window #1 (735.5 pt). Wider than the capsule window and slightly taller than the
capsule — in this launch state nothing visible was drawn in it. Possibly the orb/blossom surface
or launcher shell canvas (unconfirmed). Screenshot: `reference/shots/window-26816.png` (509×150, blank).

## What this implies for Starfall's launcher

- Two floating (layer-104) borderless windows at top-center: one 397×169, one 509×150 — reproduce
  these exact dimensions and anchoring (y=0 flush to the top, centered on the screen).
- The status capsule is dark, pill-shaped, ~235×30 pt, with a leading status string and a trailing spinner.
- Status strings seen: "Starting voice...". Others from public docs: "Connecting…", "Starting voice…",
  "Listening", "Working", "Talk or type", "Paused".

## Not yet captured

- Launcher panel with the instructions text field (hotkey-opened state) — needs the launcher opened
  via shortcut / typed state (may consume GPT quota).
- Ink overlay glass cards and drawing colors (needs a running task).

## Launch sequence from the 10-second screen recording (`reference/shots/launch.mov`, frames in `reference/shots/launch-frames/`)

Recording started 3 s before `open -na Skydive.app`. Timestamps are recording time (Skydive appears at ~4.5 s):

| Time | What is on screen |
|---|---|
| 4.5 s | Nothing yet (desktop) |
| 5.0 s | Launcher text field "Control computer" (dark rounded field) at top center, plus usage notice `Paused · 8% of weekly limit left [Continue]` and faint line `Weekly limit · 8% left` below |
| 5.5 s | Blossom orb (blue 5-lobed cloud + dark navy drop glyph, ~60 pt) centered at top, pill `Connecting…` with white circular stop dot overlapping the orb's lower edge |
| 6.5–8.5 s | Same `Connecting…` + orb state (no zoom/transition observed in 0.5 s sampling) |

Observations:
- The "cloud" look = the **blue blossom orb** with the dark navy teardrop in its centre, sitting above the status pill.
- Pill with spinner (`Starting voice…`) is the state when launched from the cold copy; pill with stop dot (`Connecting…`) after it.
- Orb is ~60 pt wide, centered horizontally, top ≈ 24 pt below screen top; pill top ≈ 45 pt below screen top (overlaps orb bottom).
- The launcher text field `Control computer` is a rounded dark field (~185 pt wide) at top center, slightly higher than the pill; it appears in the launcher-open state.
- Usage notice style: dark translucent capsule, left status dot/text, blue `Continue` button pill on the right.
- Rich 0.5 s sampling shows no visible motion of the orb during Connecting; motion (breathing/shimmer) may exist at finer scale.
