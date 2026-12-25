# OpenAI Skydive (macOS) — Reverse Engineering Notes

A static-analysis write-up of **Skydive**, the macOS computer-use companion app bundled with ChatGPT for macOS.

- Sample: `Skydive.app` (43 MB), version `26.1213.1002518`, commit `8669f6d18f21afd95f8c96c3555a3cce6f89c687`
- Architecture: arm64 Mach-O (18 MB stripped main binary) + `LiveKitWebRTC.framework` + `SkydiveHelper.app` (LaunchAgent / XPC Mach service)
- Tooling: REA 7.1.0 with the Hopper Disassembler provider, `strings`, `otool`, SQLite schema inspection, and live process inspection
- Author: independent third-party research; not affiliated with or endorsed by OpenAI

> **Scope:** This repository contains the written research results plus the decompiled pseudocode output. It does **not** redistribute the application binary, frameworks, or original resources.

## TL;DR

Skydive is a **voice-first macOS computer-use agent client**:

- **On-device:** captures screen video with ScreenCaptureKit + VideoToolbox (H.264) and microphone/system audio as 48 kHz stereo PCM → Opus, then connects to OpenAI over WebRTC (`LiveKitWebRTC`).
- **Cloud:** server-side models (`sd-fast` / `sd-ultrafast`) reason over frames + audio and emit (1) speech on the WebRTC audio track and (2) a text **command DSL** over a WebRTC DataChannel using the `SkydiveEvents/1` protocol.
- **Execution:** the app parses commands locally, injects keyboard/mouse input with CGEvent / IOHIDPostEvent, draws on-screen annotations, maintains task state in SQLite, and uploads command results plus a fresh frame — closing the `screenshot → command → action → screenshot` loop.
- **Auth:** reuses the local Codex CLI `app-server` session (shared with ChatGPT.app) to obtain ChatGPT tokens.
- **Extras:** remote control of another Mac (`RemoteDesktop`), a persistent global-hotkey helper (`SkydiveHelper`), usage/quota reporting, and a full onboarding flow.

## Highlights of the Design

1. **Model-facing coordinate system is separate from desktop coordinates** — the model always reasons in “picture pixels” (e.g. `100 picture pixels span ...`). Multi-display layouts are composed as a large current-display image plus thumbnails, and `moveX,Y` into the big image switches displays. Retina scaling, display UUIDs, and point conversion stay on the client.
2. **Stateful input protocol** — held keys/mouse buttons are first-class state, with an explicit `release` command (`Use release before text when any keys or modifiers are held.`). Physical user input can interrupt the agent and release all held inputs.
3. **Dual pointer injection backends** — CGEvent by default, plus `IOHIDPostEvent + HID Manager` for Pointer Lock apps/games (`relativeMouseMethod: cgEvent / ioHIDPostEvent / ioHIDManager`).
4. **Focus-safe launcher** — a non-activating `NSPanel` plus focus-borrowing machinery (`SecureInputFocus`, `BorrowedFocusNotifications`, `KeyWindowTracker`, `SyntheticAppFocusEnforcer`) so showing the agent UI does not steal focus from the target app.
5. **Semantic shortcuts** — the model requests `spotlight`, `mission_control`, `show_desktop`, etc. via `symbolic_hotkeys`; the client maps semantics to physical hotkeys.
6. **Safety review inside the action loop** — `confirm MILLISECONDS X,Y`, `confirm.cancel`, `inspect`, and `computer.safety.started/finished` events allow visual confirmation and auto-review before risky actions.
7. **Latency observability** — NTP-aligned timestamps across capture, queue, encode, engine request, first token, injection, and frame completion, plus a `DisplayFrameFence` to drop stale frames.
8. **Server-driven behavior** — command syntax, system prompt, prompt hash, model choices, task limits, context reset controls, and reasoning effort are supplied by the server, so behavior can evolve without shipping a client update.
9. **SQLite sync engine** — revision-based optimistic concurrency, writer fencing, a persistent outbox, encrypted/sealed blobs, and a single-session reservation per account.
10. **Notes as a virtual filesystem** — per-task notes with patch syntax (`*** Begin Patch`) for durable, low-token memory.

## Repository Layout

| Path | Contents |
|---|---|
| [`README.md`](README.md) | Overview and key findings |
| [`docs/ANALYSIS.md`](docs/ANALYSIS.md) | Full reverse-engineering report (modules, protocols, DSL, capture, state, UI, build-it-yourself blueprint) |
| [`docs/DECOMPILATION_NOTES.md`](docs/DECOMPILATION_NOTES.md) | Notes on the Hopper/REA decompilation coverage, file format, and search recipes |
| [`docs/NAMED_OBJC_METHODS.md`](docs/NAMED_OBJC_METHODS.md) | Index of 434 named Objective-C methods (class, selector, address) |
| `decompiled/` | Skydive main binary: 83,961 pseudocode `.c` files + index/journal + notes |
| `decompiled-named/` | 434 named Objective-C methods for the main binary + `INDEX.md` |
| `decompiled-helper/` | SkydiveHelper: 1,218 pseudocode `.c` files (100%) + 14 named methods + index |
| `decompiled-livekit/` | LiveKitWebRTC: 24,270 pseudocode `.c` files + indexes + notes |
| `sve-functions/` | Raw ARM64 disassembly for the 111 LiveKitWebRTC functions with ARM SVE instructions |
| `hopper-skipped/` | Raw disassembly for 3 functions Hopper could not decompile |
| `rea-reports/` | 12 REA reports (plists, hardening, dylib resolution, analyze overview, dispatch metadata) |
| [`DISCLAIMER.md`](DISCLAIMER.md) | Legal / licensing notes |
| [`LICENSE`](LICENSE) | MIT license for the original written analysis |

## Decompilation Coverage (Summary)

| Binary | Hopper functions | Pseudocode exported | Notes |
|---|---:|---:|---|
| `Skydive` (main app) | 83,964 | 83,961 | 3 addresses return null pseudocode (thunk/data) |
| `SkydiveHelper` (XPC LaunchAgent) | 1,218 | 1,218 (100%) | 14 named ObjC methods |
| `LiveKitWebRTC.framework` | 24,279 | 24,270 | 3 crashes/nulls + 5 nulls; 111 SVE functions also have raw `objdump` disassembly |
| LiveKitWebRTC SVE functions | 111 | — | Real ARM64 disassembly (Hopper crashes on SVE) |
| `hopper-skipped` functions | 3 | — | Real `objdump` disassembly included |

Also collected 12 REA non-decompilation reports: Info.plist, LaunchAgent plist, helper plist, binary hardening, dylib resolution tracing, `analyze` overview, and full Objective-C dispatch metadata.

## Method (Summary)

- Used REA 7.1.0 (`rea-agents@7.1.0`, Node >= 26.12.1) with the Hopper Disassembler 6.6 provider for `analyze`, `inspect-native-dispatch-metadata` (≈720 KB dispatch metadata: 529 Objective-C classes, 1,914 ivars), and full `decompile-all` runs.
- Cross-checked with `strings`, `otool -L`, SQLite schema inspection, and live `lsof`/`ps` observations while Skydive and the Codex `app-server` were running.
- The main binary is stripped of symbols but retains Swift type/property reflection, Objective-C class/ivar/method metadata, assertion strings, and embedded source paths.

See [`docs/ANALYSIS.md`](docs/ANALYSIS.md) for the complete technical report.
