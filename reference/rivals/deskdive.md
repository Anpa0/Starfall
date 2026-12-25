# DeskDive — competitive research (verified 2026-12-25)

Source: Deepseek V4.1 Flash research subagent, verified against GitHub API + source on 2026-12-25. Reddit was unreachable; coverage = HN + awesome-lists.
Upstream: https://github.com/lymvista/DeskDive

## Snapshot

- Repo **10 days old** (created 2026-12-15), 6,186 stars, 705 forks, 59 open issues, MIT OR Apache-2.0. [API](https://api.github.com/repos/lymvista/DeskDive)
- Latest release **v0.4.2 (Dec 21)**; `main` already **v0.5.0**. [Releases](https://github.com/lymvista/DeskDive/releases)
- **Install workaround unchanged:** macOS binaries unsigned, not notarized; `xattr -d com.apple.quarantine` after verifying SHA256SUMS. `.app` bundle PR (#46) still draft. ([SECURITY.md](https://github.com/lymvista/DeskDive/blob/main/SECURITY.md), [docs/macos.md](https://github.com/lymvista/DeskDive/blob/main/docs/macos.md))

## Architecture

- **Stack:** single Rust binary (edition 2024, ~263 `.rs` files, ~144k lines), tokio, ratatui/crossterm TUI, tiny-skia + cosmic-text vector HUD, hand-rolled ObjC runtime calls in Rust for NSPanel, three small `.m` files for capture/input-tap/recording. No Electron, no webview, no Swift. ([Cargo.toml](https://github.com/lymvista/DeskDive/blob/main/Cargo.toml), [appkit.rs](https://github.com/lymvista/DeskDive/blob/main/src/overlay/macos/appkit.rs))
- **Layers:** TUI/CLI/MCP entry points → single-writer resident daemon (`runtime.lock`, 0700 Unix socket) → **5-role inference router** (`Speech`, `Brain`, `Decide`, `Motor`, `Verify`; only Brain required; motor defaults to direct, verify to OS checks) → four desktop backends. ([docs/architecture.md](https://github.com/lymvista/DeskDive/blob/main/docs/architecture.md))
- **Capture:** **screenshot-per-turn**; `SCScreenshotManager` on macOS 14+, Quartz fallback below; HUD excluded from frames. Realtime models get pushed frames (default 15 fps, max 30, one in-flight + one replaceable successor per recipient, 32 MiB session budget). ([docs/macos.md](https://github.com/lymvista/DeskDive/blob/main/docs/macos.md), [docs/realtime.md](https://github.com/lymvista/DeskDive/blob/main/docs/realtime.md))
- **Backends:** BYO keys or local: DeepSeek, OpenAI-compat, Anthropic, Gemini, Gemini Live, Qwen Omni Realtime, Ollama, local Whisper via `openai-transcribe`, Cerebras. ([deskdive.example.toml](https://github.com/lymvista/DeskDive/blob/main/deskdive.example.toml))
- **Agent loop:** inside the Rust daemon (`Owner`, `PolicyGate`, hold/release, drift rechecks). Alternatively a coding agent drives the desktop via 6 stdio MCP tools (`desktop_observe`, `desktop_act`, `overlay_annotate`, `session_status`, `session_resume`, `session_stop`). ([docs/cli-and-tui.md](https://github.com/lymvista/DeskDive/blob/main/docs/cli-and-tui.md))

## Look and feel

- **No global-hotkey launcher** — run `deskdive ui` / `deskdive run`, or MCP. Hold **F8** = "point here" during a session. ([README](https://github.com/lymvista/DeskDive#usage))
- **Terminal UI:** ratatui console, tabs `1 Live · 2 Models · 3 Activity · 4 System`, two-pane list/detail, 3-step wizard, 8 locales. Functional, understated. ([docs/cli-and-tui.md](https://github.com/lymvista/DeskDive/blob/main/docs/cli-and-tui.md))
- **HUD:** floating `NSPanel`, styles `pill` (top-right default) / `companion` (character with skins) / `tray-only`. Phase cues: `Thinking, Locating, Moving, Clicking, Dragging, Scrolling, Typing, Checking`. Risky actions raise a local **Confirm/Cancel** card; annotations draw circle/box/arrow/label click-through; HUD excluded from captures. ([docs/configuration.md](https://github.com/lymvista/DeskDive/blob/main/docs/configuration.md), [overlay/mod.rs](https://github.com/lymvista/DeskDive/blob/main/src/overlay/mod.rs))
- **Stop:** double `Escape`, HUD Stop, tray, `deskdive session stop`; physical mouse/key pause releases held inputs (5.6–11 ms p50 on M4). ([benchmarks.md](https://github.com/lymvista/DeskDive/blob/main/docs/benchmarks.md))
- **Settings:** `deskdive.toml` + TUI System tab + `deskdive provider|config|credential` CLI; keys stored 0600 or env.

## Capabilities vs Skydive

| Capability | DeskDive |
|---|---|
| Voice | Yes: cpal mic, full-duplex realtime (Gemini Live, Qwen Omni), local Whisper STT, wake words, optional TTS. |
| System audio | **No** — mic only (`capturesAudio = NO` in recorder). |
| Multi-display | Partial: `monitor_id` per observation, HUD pinning, SCK multi-display since v0.3, but default capture spans the whole virtual desktop (#35, open). |
| Accessibility tree | Yes: semantic snapshots + focus gating (250 ms bounded AX worker). Primary pointer targeting still coordinates. |
| Replayable tasks | **No user-facing task replay.** "Replay" is a HUD animation of step history. |
| Overlay drawing | Yes: `overlay_annotate` Guide mode (circle, box, arrow, label). Broken on Windows 0.3 (#134). |

## Install story

- `curl …/install.sh | sh` → `~/.local/bin/deskdive` with SHA-256 verify; or `cargo install`. **No Homebrew formula.** Unsigned → Gatekeeper quarantine workaround; grant Screen Recording **and** Accessibility, restart terminal. Minimum macOS 11 (SCK needs 14+). No `.app` bundle shipped. Binary ~10–17 MiB stripped.

## Health

- **Extreme velocity:** 7 releases in 10 days, 108 merged PRs, 21 open, 92 issues filed / 54 closed, 40 contributors; last push 2026-12-25 04:35Z.
- **License:** MIT OR Apache-2.0. AI-written PRs explicitly welcome. Two-track governance (small fixes direct, large features `queued-for-consolidation`).
- **HN launch skeptical** (38 pts, 8 comments): "First commit was today…", "50 open source versions of this in the past day… what's the moat", "binary size doesn't matter when the LLM is the bottleneck". Maintainer: "no real moat… teaming up beats 50 forks". ([HN 50905062](https://news.ycombinator.com/item?id=50905062))
- DeskDive is one of a Dec 15–18 wave of Skydive clones (Freefall 27k→43k, Opensky ~5k + 615-pt HN thread, iCode Dive, localdive…). Stars reflect a launch wave as much as maturity.

## Weak spots and real complaints

- **macOS thinnest-tested platform** — maintainer works on Linux X11; macOS pass ran on one remote M4; several macOS paths hardware-gated/unverified.
- **Silent/spurious pauses around Confirm** — #149 (16 comments, open): task pauses after Clicking Confirm with no reason; `target_changed` still reproduces on 0.5.0; clicking Confirm can itself register as physical takeover (#299, #310).
- **Multi-monitor:** default capture sends whole virtual desktop (#35); no multi-instance flag (#295).
- **Text entry fails closed:** AX can't prove focus in some apps, typing blocks by default (#146); incomplete HUD window exclusion on macOS 26.6 (#165).
- **Churn:** three config schemas in ten days; ACP deprecated one release after shipping; docs overstate macOS coverage.

## Worth borrowing for Starfall

1. **Split roles, not monolith prompts:** Brain (cloud) + Decide/Verify (local heuristics) + Speech; graceful degradation.
2. **Screenshot-per-step default, streaming only for realtime models** — per-recipient mailbox (1 in-flight + 1 replaceable), fps cap, frame-delivery barrier that never blocks voice interruption. Maps cleanly to Swift actors.
3. **Safety state machine:** single privileged owner; physical takeover via CGEventTap filtered to `pid != 0`; bounded hold release with hard cap; priority release during drag; drift recheck with a **typed, visible pause reason** (their top complaint is the missing reason).
4. **Local Confirm gate that MCP/model callers cannot approve**; explicit `guide`/`dry_run`/`step_confirm`/`standard` mode ladder.
5. **HUD excluded from capture** via SCK filter exclusion (not cropping).
6. **Semantic snapshot as separate time-bounded channel** (250 ms AX worker; fail-closed on secure input).
7. **Observability:** observation IDs with expiry, idempotent request IDs, JSONL session-facts stream.
8. **HUD phase-cue vocabulary** — cheap to replicate, gives the "shows what it's doing" feel.
9. Avoid: giant TOML surface before default flow works; no global hotkey; single-instance `runtime.lock`; silent fail-closed paths.
