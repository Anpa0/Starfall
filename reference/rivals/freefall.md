# Freefall — competitive research (checked 2026-12-25)

Source: Kimi K3.1 Pro research subagent, verified against repo/issues/releases on 2026-12-25.
Upstream: https://github.com/walidboulanouar/freefall

Scope: current `main` and v0.3.1; source/docs/issues read, **not hands-on tested**. Freefall is only ten days old, so most capability claims remain first-party.

## 1. Architecture

- **Components:** native Swift/SwiftUI macOS app; Python planner/brain, CLI, safety gate and MCP server; Rust Windows/Linux clients plus Rust protocol/parser/gate crates. The app normally launches its own brain and talks to it over loopback WebSocket, `ws://127.0.0.1:8765/v1/session`; a remote brain is opt-in. Swift captures and executes input locally, while planning runs at the configured hosted or local model provider. ([Protocol](https://github.com/walidboulanouar/freefall/blob/main/protocol/README.md), [source tree](https://github.com/walidboulanouar/freefall/tree/main/src/freefall))
- **Capture is continuous, not screenshot-per-turn:** `SCStream`, default cap **4 fps**, 1280-pixel maximum edge, JPEG 0.7, change-gated frames and timestamps. One-shot `SCScreenshotManager` watchdog fallback for a quiet/stalled stream. Ordinary planning sends the newest frame each planning turn; preview Live mode sends roughly 1 fps while speaking and less when idle. ([Capture.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallClient/Capture.swift), [README](https://github.com/walidboulanouar/freefall#how-it-works))
- **Two action paths:** streamed planner commands execute line-by-line through a local safety gate; a separate fast "decision" backend handles bounded judgments. Live mode uses one realtime multimodal model with `act/find/check/say/task` tools. ([README](https://github.com/walidboulanouar/freefall#how-it-works), [live agent](https://github.com/walidboulanouar/freefall/tree/main/src/freefall/live))
- **Models/BYO keys:** OpenAI Responses/Realtime, Anthropic, Gemini/Live/Computer Use, OpenRouter, DeepSeek, Vercel, Ollama, LM Studio, vLLM and OpenAI-compatible servers; ChatGPT-plan authentication through Codex CLI. Keys in Keychain. Local speech recognition: Parakeet, Canary, Whisper; hosted transcription optional. ([Provider directory](https://github.com/walidboulanouar/freefall/tree/main/src/freefall/providers), [README model table](https://github.com/walidboulanouar/freefall#use-any-model))

## 2. Look and feel

- **Invocation:** configurable global push-to-talk, default **hold ⌃Space** (⌃⇧Space on multi-keyboard-layout Macs); configurable "open command box" shortcut and typed input. ([Shortcuts](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallApp/SettingsView.swift))
- **Composer:** a **360 pt menu-bar popover**, not a separate launcher window. Placeholder "Ask Freefall to do something," circular mic button, Live toggle, segmented Dry-run/Background/Drive/Guide picker, destination disclosure, "Now" running-step timeline, Stop, Recent history and Settings/Quit footer. ([PopoverView.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallApp/PopoverView.swift))
- **On-screen treatment:** a **28 pt animated teardrop companion** with breathing, listening rings, thinking shimmer and state glyphs. Material status capsule with stop button; confirmations become countdown capsules with **Cancel / Now**. Full-screen, per-display, screen-saver-level panels are click-through except over the pill. Motion trails/ripples show actions; Guide supports labels, circles, arrows, highlights and fading ink, plus a speech bubble. ([BuddyViews.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallClient/UI/BuddyViews.swift), [Overlay.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallClient/UI/Overlay.swift))
- **Stop:** **Esc twice within one second** always stops and releases held input; one Esc clears drawings. Stop also in composer/status pill. Mouse movement or typing interrupts Drive/Dry-run; Background leaves the user's pointer alone. ([Protocol](https://github.com/walidboulanouar/freefall/blob/main/protocol/README.md), [README modes](https://github.com/walidboulanouar/freefall#the-macos-app))
- **Settings:** General, Voice, Models, Safety, Shortcuts, Privacy, About — speed, buddy/cursor following, drawing visibility, whole-screen vs one-app capture, password-manager masking, local voice, per-app notes/memory, confirmation countdown, Drive consent, pointer tolerance, brain auto-start, update checks. ([SettingsView.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallApp/SettingsView.swift))

## 3. Capabilities vs the Skydive feature set

| Area | Freefall |
|---|---|
| Voice | Push-to-talk with partial transcripts and early action; optional always-on/full-duplex Live preview; spoken replies via local or OpenAI voices. |
| System audio | **Not found** — mic/WAV input only, no system-audio capture. ([Capture.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallClient/Capture.swift), [Audio.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallClient/Audio.swift)) |
| Multi-display | Retina/multi-display aware, but normal capture selects **one display** (initially main). Not simultaneous all-display planning. |
| Targeting | **Hybrid:** screenshot coordinates plus accessibility elements as `#N`, rechecked before activation. Background mode defaults to AX press/focus/text insertion without moving the pointer; Drive uses real mouse/keyboard. ([Protocol](https://github.com/walidboulanouar/freefall/blob/main/protocol/README.md), [AX.swift](https://github.com/walidboulanouar/freefall/blob/main/app/Sources/FreefallClient/AX.swift)) |
| Saved/replayable tasks | **Yes — real routines, not just timing replay.** Eligible completed tasks produce reviewable routines with semantic AX role/label steps. `run <name>` re-resolves each element against fresh frames, applies safety/confirmations, hands unresolved `plan` steps back to the planner. Limits: **32 routines, 40 steps**. No scheduler. `freefall replay runs/` is only timing data. ([routines.py](https://github.com/walidboulanouar/freefall/blob/main/src/freefall/server/routines.py), [recording](https://github.com/walidboulanouar/freefall/blob/main/src/freefall/tasks/routines.py)) |
| Clipboard/files | No dedicated clipboard or general filesystem tool documented. Open apps/folders/URLs/mailto, type/insert answers, WAV voice input. |

Other: MCP control, offline demo/doctor, per-app notes, local task memory/history, password masking, private one-app sharing, instant no-model commands, Windows/Linux previews.

## 4. Install story

- **macOS 14+, Apple silicon only** (Intel unsupported, active request [#1238](https://github.com/walidboulanouar/freefall/issues/1238)).
- **Ad-hoc signed, not Developer-ID signed, not notarized.** DMG needs "Open Anyway" or right-click → Open. No-sudo installer verifies SHA-256 then clears quarantine. ([v0.3.1](https://github.com/walidboulanouar/freefall/releases/tag/v0.3.1))
- End users never install Python: DMG embeds relocatable CPython 3.13 with hash-locked deps and ONNX speech. ([dmg_brain.py](https://github.com/walidboulanouar/freefall/blob/main/scripts/dmg_brain.py))

## 5. Health and reception

- **42,980 stars, 7,175 forks, MIT.** Created **2026-12-15**, last push 2026-12-25. Releases v0.2.0/v0.3.0/v0.3.1 on Dec 15/17/23.
- **404 open issues, 2,107 open PRs** (maintainer ports outside PRs rather than merging). Issue quality unusually detailed.
- Little independent validation: HN launch 9 points, no comments; "far too slow" anecdote from Dardo's author, no benchmark. ([HN](https://news.ycombinator.com/item?id=50901733), [Dardo thread](https://news.ycombinator.com/item?id=51011192))

## 6. Weak spots users actually report

- **False typing success:** Background mode on macOS 15.5 returned `ok` while TextEdit stayed empty ([#214](https://github.com/walidboulanouar/freefall/issues/214)).
- **Silent bad capture:** `mss` backend produced wallpaper-only frames when Screen Recording permission missing ([#3035](https://github.com/walidboulanouar/freefall/issues/3035)).
- **Stale task contamination:** interrupted CLI runs leave queued SQLite tasks that enter later planner prompts ([#3034](https://github.com/walidboulanouar/freefall/issues/3034)).
- **Live-mode correctness:** scrolled Chrome's tab strip claiming page-scroll success ([#3026](https://github.com/walidboulanouar/freefall/issues/3026)); `open` omitted from Live's usable-command prompt ([#3027](https://github.com/walidboulanouar/freefall/issues/3027)).
- **Voice-boundary bug:** VAD decisions change with PCM chunk boundaries ([#2333](https://github.com/walidboulanouar/freefall/issues/2333)).
- Release churn: v0.3.0 broke on-device Parakeet/Canary downloads; v0.3.1 fixed fast.

## 7. Best ideas to borrow

1. **Four-mode interaction model:** Dry-run, pointer-preserving AX Background, explicit Drive, ink-only Guide.
2. **Semantic saved routines** — replay role/label-based steps against fresh AX state; hand unresolved steps back to planning. *(Note: this is the rival's answer to our replay pitch; Starfall must go beyond it — flows as first-class, editable, composable, schedulable objects.)*
3. **Privacy as visible UI:** one-app capture, password masking, "Screen → OpenAI" destination text, disclosure before first frame.
4. **Independent safety gate:** confirmations overlap model streaming; credentials/payments/closing/sending always require approval; Esc-Esc; repeat-action guards.
5. **Local-first options without forcing them:** local STT/planner, offline demo and dry-run onboarding.
6. **MCP and instant commands:** expose observe/act/stop/mode to other agents; scroll/tab/zoom/open without a model round trip.
7. **Operational polish:** readiness/doctor output, redacted diagnostics, checksums/SBOM, per-app notes, bounded local history.
