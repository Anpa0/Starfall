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
- Orb/blossom artwork state (window #1 content during listening/working).
- Ink overlay glass cards and drawing colors (needs a running task).
- Animation timings (need screen recording of the transition).
