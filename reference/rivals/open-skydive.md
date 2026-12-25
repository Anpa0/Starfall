# open-skydive + Skydive's own look-and-feel — research (as of 2026-12-25)

Source: Hy4.1 Flash research subagent, verified 2026-12-25.

## A) Anil-matcha/open-skydive

Upstream: https://github.com/Anil-matcha/open-skydive

### Health & provenance
- **4,859 stars, 773 forks, MIT**, 57 commits, 13 contributors, last commit 24 Dec 2026 (`--speak` system TTS). Repo created **2023-11-10 and repurposed** for Skydive in Dec 2026 — stars partly catch-the-wave enthusiasm (1,862 v0.1.4 DMG downloads vs 4.9k stars). Latest release **v0.1.4 (18 Dec 2026)**: macOS DMG 151 MB, Windows MSI, Linux AppImage, SHA256SUMS, SBOM.
- Notarization inconsistent: README says "not notarized yet" ("Open Anyway"), and v0.1.0 had claimed a notarized Developer-ID build. ([release.yml](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/.github/workflows/release.yml))

### Architecture
- **One Python brain + one native client per OS**, loopback WebSocket `ws://127.0.0.1:8765/v1/session`, JSON envelopes `{type,id,session,ts,data}` validated against a JSON-Schema protocol (`additionalProperties: false`), 13-byte header for binary media frames. ([MONOREPO.md](https://github.com/Anil-matcha/open-skydive/blob/main/clients/MONOREPO.md))
- Python (`src/openskydive/`) = planner loop, providers, safety gate, voice/MCP server. SwiftUI/AppKit (`app/`) = macOS client. Rust (`clients/`) = Windows/Linux.
- **Capture:** ScreenCaptureKit continuous stream, change-gated by `SCFrameStatus` + a 256×160 luma sample grid (threshold 6, returns changed rect), downscaled maxEdge 1280, JPEG q0.7, default 4 fps, 1 s heartbeat; own windows hidden via `sharingType = .none`. One chosen display only — no multi-display mosaic. ([Capture.swift](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/app/Sources/OpenSkydiveClient/Capture.swift), [FrameGate.swift](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/app/Sources/OpenSkydiveClient/FrameGate.swift))
- **Agent loop:** streams model output one line at a time; each completed line dispatched immediately through safety gate → executor while the model keeps writing (first click can land before the reply finishes), then fresh frame → next turn. Line DSL: `move, click, double, drag, scroll, type, press, wait, open, say, done`, element-by-number `#N`, drawing commands. ([brain/loop.py](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/src/openskydive/brain/loop.py))
- **Backends:** API keys (openai/anthropic/gemini/openrouter/deepseek), local (ollama/lmstudio/vllm/rapid-mlx/OpenAI-compatible), subscription via **Codex CLI / Claude Code CLI** signed-in auth (tools disabled), `fake:` demo. Always-on realtime `live/` layer (OpenAI Realtime, Gemini Live, Qwen) and a Dexter gesture→command mapper; `openskydive mcp` exposes `openskydive_act`.
- **Accessibility/privacy:** AX wrapper reads target app tree, elements addressed `#N`; `AXSecureTextField` values never read; Private mode binds to one app instance (pid + start time), fails closed, masks/crops capture to target windows; `--exclude-app <bundle id>`; `--check-steps` verifies each action on screen. ([AX.swift](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/app/Sources/OpenSkydiveClient/AX.swift), [SECURITY.md](https://github.com/Anil-matcha/open-skydive/blob/main/SECURITY.md))
- **Safety:** CLI dry-run default; Esc×2 in 1 s; mouse/keyboard pause; confirmation for send/delete/pay/credentials (10 s countdown pill); optional external decider (`gemini-decision:` or local `nemotron`); no telemetry; local JSONL logs in `runs/`.
- **Replay:** `openskydive replay runs/` = timing table from JSONL with six clocks (`see`, `send`, `think`, `act`, `app`, `check`). Not task replay.

### Look and feel (from source)
- **Invocation:** hold **Control+Space** to talk (auto-moved to ⌃⇧Space if taken); **⇧⌘Space** opens command box; Esc×2 always stops.
- **Launcher:** menu-bar app, **360 pt wide popover**: header with "DropMark" logo + "OpenSkydive" + status dot/word + gear; "what streams, and to whom" disclosure; 40 pt rounded input field with 28 pt circular mic button; "Hold ⌃Space to talk from any app" hint; **Live** toggle + mode segments (Dry-run / Background / Drive / Guide); "Now" step timeline with stop button and elapsed timer; recent tasks. Floating `NSPanel` command box fallback if the menu-bar icon is hidden by the notch. ([PopoverView.swift](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/app/Sources/OpenSkydiveApp/PopoverView.swift))
- **Buddy ("Drop"):** 28 pt teardrop glyph, glides along an arc to the target (0.55–1.2 s), 12-dot trail, 0.6 s expanding click ripple, breathes at 3.6 s period; concentric mic rings while listening, shimmer band every 1.1 s while thinking, amber waiting, red error, green done. Under it a **26 pt frosted capsule** with status word (`Listening`, `Thinking`, `Working`, `Waiting for you`, `Paused`) + circular stop button; 264×140 speech bubble types on at 22 ms/char. ([BuddyViews.swift](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/app/Sources/OpenSkydiveClient/UI/BuddyViews.swift))
- **Palette:** "canopy" orange `#FF6233` light / `#FF7246` dark, sky blue `#5E9BFF`, amber `#F2A600`, pink-red `#E3365A`, green `#1FA971`; `.ultraThinMaterial` surfaces, hairline strokes, spring animations, Reduce Transparency/Contrast/Motion support. ([Theme.swift](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/app/Sources/OpenSkydiveClient/UI/Theme.swift))
- **Ink overlay:** per-display `NSPanel` at `.screenSaver` level, click-through except over pills, hidden from own capture; shapes `circle`, `highlight` (2.5 pt stroke + 14% fill), `arrow`, `label`, `text`, dashed `rect`; default TTL **1200 ms** with 0.8 s fade, Guide ink 6 s, clipped to target windows, max 24 entries; confirmation pill counts down, defaults "no". ([Overlay.swift](https://raw.githubusercontent.com/Anil-matcha/open-skydive/main/app/Sources/OpenSkydiveClient/UI/Overlay.swift))
- **Onboarding:** no-permission scripted practice preview + 6 steps (Screen Recording, Accessibility, Input Monitoring, pick model, dry run); `openskydive doctor`.

**Notable:** open-skydive's UI is nearly identical in structure to Freefall's (teardrop buddy, 360 pt popover, same four modes, similar palette concept). One likely copied the other; treat the shared pattern as a generic "clone look", not a Skydive look.

### Capabilities vs Skydive
Gaps: **no live desktop video over WebRTC** (4 fps change-gated JPEG), no continuous audio streaming into the default planner, no multi-display composition, no Touch ID approval, no system-audio capture.

### Weak spots & complaints
- Unsigned trust friction (macOS Open Anyway; Windows Smart App Control blocks MSI, [#749](https://github.com/Anil-matcha/open-skydive/issues/749)).
- Latency/reliability: simple typed request stuck "Thinking" ~80 s via ChatGPT plan (#735); Windows can't recognize/close installed apps (#760); CLI subcommand crash (#759).
- Packaging: AppImage needed glibc 2.43 (#729); umask 002 broke brain start (#727).
- Security: no documented defense against prompt injection from screen content; safety-gate heuristics unspecified; "Treat 3.5k stars as interest, not proof of hardening" ([starlog teardown](https://starlog.is/articles/ai-agents/anil-matcha-open-skydive)).

---

## B) Skydive's look-and-feel (public sources) — Starfall's design reference

### Visual identity
- **Blossom orb:** soft glowing **blue 5-lobed cloud/blossom** with a dark navy rounded teardrop "drop" cursor glyph in the center. Dock icon = white rounded tile with the blossom + drop. ([MacStories Dock photo](https://cdn.macstories.net/images/uploads/2026/12/14/skydive-macos-dock-hover.png), [AYDesign orb capture](https://www.aydesign.ai/_media/f8257272fb73093ce0308c83.webp))
- ChatGPT sidebar entry: small grey blossom icon; tooltip "Open Skydive".

### Launcher / composer panel
- **Position: top center of screen**, draggable to either top corner. ([Help Center](https://help.openai.com/articles/20001745))
- Floating top bar ("Skydive Launcher" AX window): "Instructions" text area; buttons "Speak to Skydive", "Stop Skydive", "Mute/Unmute microphone", "Expand voice input", "Cancel voice connection"; placeholder "Control computer"; statuses "Connecting…", "Starting voice…", "Listening", "Working", "Talk or type". Launch shortcut again or **X** minimizes (not quit); **⌘D** toggles Voice/Typing in the same session; "Keep focus in Skydive" (Automatic) controls typing follow-ups while it operates other apps. ([Help Center](https://help.openai.com/articles/20001745), [ChatGPT docs](https://learn.chatgpt.com/docs/features/skydive))
- **Status pill under orb:** frosted dark capsule with task title or state word (`Listening`, `Working`) + white circular stop button; label visible ~1–4 s then fades. ([AYDesign](https://aydesign.ai/blog/ai-agent-user-interface-skydive))
- **Pointer styles:** "System Cursor (Takeover)" vs keeping your pointer parked (second triangular agent cursor photographed). 

### Ink overlay / on-screen feedback
- Full-screen transparent click-through overlay; model draws **translucent light "glass" annotation cards** with rounded corners, subtle shadow, dark sans-serif text placed beside relevant windows (e.g. two ~300 px cards summarizing Mail threads to the right of Mail), plus **coral/red ink accents** — circled days on a calendar, red line, maroon dot. Writes text on screen; makes text red/bigger on request; labels players and keeps score (Photo Booth); circles buttons in a photo editor. ([OpenAI](https://openai.com/index/meet-skydive/), [MacStories](https://www.macstories.net/stories/openais-skydive-redefines-computer-use-again/), [AYDesign](https://aydesign.ai/blog/ai-agent-user-interface-skydive))
- **Ink DSL:** `canvas` command + `box, line, arc, circle, polyline, label` (text styles `largetitle/title1/headline/body/footnote`), `platter`, ink tools (`pen, eraser, color, width, stroke, fill, drawing_id, canvas_id`), up to **32 canvases**. Replies short-lived while speaking/working, stay ~20 s after; remove via hover + **X in upper-left corner**, or "clear". ([wr-web teardown](https://raw.githubusercontent.com/wr-web/openskydive/main/docs/REVERSE_ENGINEERING.md))
- **Listening/thinking/acting cues:** on-device vDSP FFT / SpeechEnvelope drives a Metal shader (`BlossomSurface.metal`) waveform; `VoiceSounds/{start,end}.caf` + `DeadAir.m4a` keepalive; action pacing **Deliberate / Balanced / Fast**; safety strings "Checking this action for safety", "Action blocked by auto-review", "Task stopped for safety".
- **Review pause:** model issues `confirm MILLISECONDS X,Y` anchored to a screen point; UI shows "A review is pending. Click or press a key when ready, or use confirm cancel to dismiss it"; Touch ID (`LAContext`, `offersTouchID`) support. 
- **Usage metering as UI:** notices at 10/20/30/40% vanish after 20 s; ≥50% of allowance pauses the task until Continue.

### Stop gesture & takeover
- **Stop** button ends the current task without closing Skydive; **Esc twice within 1 s** (Stop button preferred when a text field has a caret, since Esc can clear a draft); launch shortcut again minimizes. Default stop shortcut **⌘⇧.**. ([Help Center](https://help.openai.com/articles/20001745), [wr-web teardown](https://raw.githubusercontent.com/wr-web/openskydive/main/docs/REVERSE_ENGINEERING.md))
- **User takeover:** "always prioritize user inputs … take control at any time by moving your mouse"; Help Center softer — moving mouse or typing "can pause Skydive, but some actions may continue"; may retake pointer when you stop moving. Client strings: physical input interrupts model actions and releases all held keys/modifiers.

### Onboarding flow
Setup prompts: Screen Recording → Accessibility ("Device Control and Data Access", drag icon into list if missing) → optional Microphone → choose global shortcut (default **⌃Space**). Bundle ships **8 practice exercises** with `PracticeVideo.mp4`, `SkydiveWelcome.mov`, ledger/calendar/podcast props; separate `SkydiveHelper.app` launch agent keeps the global hotkey alive and borrows Spotlight/input-source hotkeys on conflict. ([wr-web teardown](https://raw.githubusercontent.com/wr-web/openskydive/main/docs/REVERSE_ENGINEERING.md))

### Voice interaction feel
- Continuous live mic (48 kHz stereo PCM → Opus) + system audio + desktop video (H.264/HEVC) over WebRTC; voice goes straight into the model as audio tokens — "will often start working on the first step while you're still describing the full request" (Chrome/2048 or Gmail/compose opened mid-sentence in demos). Interrupt by talking; voice↔text with ⌘D. ([OpenAI](https://openai.com/index/meet-skydive/), [MacStories](https://www.macstories.net/stories/openais-skydive-redefines-computer-use-again/))
- Wired: "voice input feels seamless … silently nails each click"; when too fast to see, Skydive surfaces short text pop-ups ("I clicked close"); "brisk and elastic", "surreal", but setup requires many permission approvals and default speed can be too fast to follow. ([WIRED](https://www.wired.com/story/i-let-openai-skydive-loose-on-my-iphone-and-i-could-barely-keep-up/), [The Verge](https://theverge.com/ai-artificial-intelligence/1055846/openai-skydive-chatgpt-computer-use))

### Known OpenAI docs contradictions (decide for ourselves)
- "Your mouse wins" vs "some actions may continue".
- "Mouse speed" (launch post) vs "Action speed: Deliberate/Balanced/Fast" (Help Center).
- Which app receives the macOS permissions (bundle inspection says `com.openai.sky.dive`).
- Data retention claims vs flagged-session retention.
- Skydive itself requires macOS 26 and arm64; Windows support added 18 Dec 2026.
