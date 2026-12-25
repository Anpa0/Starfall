# OpenAI Skydive (macOS) — Reverse Engineering Report

- Sample: `Skydive.app` (43 MB; same build as `/Applications/ChatGPT.app/Contents/Resources/Skydive.app`)
- Version: `CFBundleShortVersionString = 26.1213.1002518` (commit `8669f6d18f21afd95f8c96c3555a3cce6f89c687`)
- Architecture: arm64 single Mach-O (18 MB) + `LiveKitWebRTC.framework` + `SkydiveHelper.app` (LaunchAgent, XPC Mach service)
- The main binary is symbol-stripped, but retains Swift type/property reflection, Objective-C class/ivar/method metadata, extensive assertion strings, and embedded source paths
- Methods: REA 7.1.0 (Hopper provider) `analyze` / `inspect-native-dispatch-metadata` (720 KB metadata, 529 Objective-C classes, 1,914 ivars), `strings`, `otool -L`, SQLite schema, and live process inspection with `lsof`/`ps`
- Runtime evidence: Skydive was running on the analysis machine, the `com.openai.sky.dive.agent` LaunchAgent was loaded, and the Codex app-server was running with ChatGPT

---

## 1. One-sentence summary

Skydive is **OpenAI's official “voice-first macOS desktop computer-use agent” client**:

- **Client side:** captures the screen (ScreenCaptureKit + VideoToolbox, H.264) and microphone/system audio (48 kHz stereo PCM → Opus), then establishes a real-time session with OpenAI servers over **WebRTC (LiveKitWebRTC)**.
- **Cloud side:** models run server-side (model codenames `sd-fast` / `sd-ultrafast`, reasoning effort `xlow..2xhigh`) and return two things: (1) speech on the WebRTC audio track, and (2) a **text command language** (`click / drag / scroll / press / hotkey / move / text / fill / canvas / confirm / task.*`, etc.) delivered over a WebRTC DataChannel using the `SkydiveEvents/1` protocol.
- **Local execution:** injects keyboard/mouse events via CGEvent / IOHIDPostEvent plus Accessibility APIs, draws on-screen annotations (ink overlay), maintains a multi-task SQLite state machine, and sends command results plus a fresh frame back — forming the `screenshot → command → action → screenshot` loop.
- **Auth/account:** reuses the **Codex CLI `app-server`** (sharing the ChatGPT.app login) to obtain ChatGPT tokens, then calls `chatgpt.com/backend-api/*` (`wham/usage`, `tbo/primary`, feedback) and `https+skydive-v1://chatgpt.com/realtime/sd` (WebRTC signaling).
- **Server task system v2:** task/history/notes state is revision-driven and bidirectionally synced between client and server, persisted in SQLite (`primary.sqlite3` was already 53 MB).
- **Extras:** remote screen/input for another Mac (`RemoteDesktop`, MessagePack + TLS exporter pairing), a persistent global-hotkey helper (`SkydiveHelper`), ChatGPT login/usage/quota prompts, and complete onboarding tutorials.

---

## 2. Modules and process architecture

### 2.1 Swift modules embedded in the binary (source paths are the best map)

| Module | Role |
|---|---|
| `Skydive` | Main app: launch/session orchestration, `EngineConnection`, `DesktopSession`, `DesktopVideo/Audio`, `VirtualInput`, `LauncherPanel`/`Composer*`/`Blossom*` UI, `SessionTasks`/`PrimaryTaskStore`, `AgentLink`, `ChatGPTLoginSession`, `SkydiveUsageMonitor`, `RemoteDesktop*`, `WebSocketLog`, `FeedbackWindow`, `SkydiveOnboarding` |
| `SkydiveTransceiver` | WebRTC session layer: `TransceiverPeer`, `WebRTCReservation`, `TransceiverConversation`, `TransceiverAudioSubmission`, `TransceiverFrameRenderer`, `ExternalScreenEncoder`, `PreparedScreenEncoder`, `TransceiverStartup`, `SignalingRedirectRejector` |
| `DesktopCapture` | Capture/encoding: `DesktopRecording`, `ScreenVideoEncoder`, `ScreenAudioEncoder`, `ScreenAudioMixer`, `ScreenFrameRenderer`, `H264AnnexBSamples`, `MovieAudioTrack` |
| `DesktopControl` | Command execution/injection: `DesktopInput`, `DesktopText`, `IOHIDMouse`, `LocalCommandExecutor`, `DesktopDrawingOverlay`, `DesktopCanvasWindows`, `InkTracking/InkMotion/InkPlayback`, `DrawingLabelLayer`, `ClickPacing`, `PointerHover` |
| `AccessibilitySupport` | AX support: `UIElementTreeTransaction`, `AXNotificationObserver`, `SystemFrontmostApplicationTracker`, `KeyWindowTracker`, `SyntheticAppFocusEnforcer`, `EventTap`, `UIRecorder`, `AXEnablementAssertion` |
| `SystemSoftware` | `CGWindow.Observer`, `SystemSound`, ScriptingBridge base classes |
| `RemoteDesktop` | Remote Mac screen: `RemoteVideo` (MessagePack transport, MP4 sample-table reconstruction, AVAssetWriter playback) |
| `SkyPermissions` | Permission onboarding panels (Screen Recording / Accessibility / Microphone system-settings links and authorization checks) |
| `SkyUI` / `Animation` / `SQLite` / `SQLiteSchema` / `Atomics` / `Logging` / `SwiftProtobuf` / `Statsig` | Shared components; `SQLite` is a custom Swift SQLite wrapper (`SQLite/Authorization.swift`, etc.); the Statsig SDK is embedded |

### 2.2 Running process model (observed)

```
ChatGPT.app (Codex Framework 159.0.8154.59)
 └─ codex app-server --analytics-default-enabled ... (PID 6020)   ← reused login/account/network requirements
 └─ codex exec-server ... (PID 6095)
Skydive.app/Contents/MacOS/Skydive (PID 6380)
 ├─ listens on ephemeral TCP ports on 127.0.0.1 / LAN (UDP x3 = WebRTC ICE/STUN + DTLS/SRTP)
 ├─ SkydiveHelper.app (PID 6785, LaunchAgent com.openai.sky.dive.agent, MachServices)
 └─ opens ~/Library/Application Support/com.openai.sky.dive/Tasks/<account-hash>/primary.sqlite3
```

- `SkydiveHelper` (255 KB, `LSUIElement`): **global shortcuts (CarbonHotKey) + an XPC service for companion startup after login/wake**. XPC protocol: `ShortcutRegistration`, `SkydiveShortcutClient`, `GlobalShortcut`, `HelperLaunchIntent`, `HelperLoginLaunch`, `CompanionLogin`, `AgentInstallation`. UI copy: “When enabled, Skydive Helper keeps the shortcut after you quit.”
- LaunchAgent plist at `Skydive.app/Contents/Library/LaunchAgents/SkydiveHelper.plist`: `BundleProgram = SharedSupport/SkydiveHelper.app/Contents/MacOS/SkydiveHelper`, `MachServices = com.openai.sky.dive.agent`, `RunAtLoad`.
- Main app entitlements/registration: `CFBundleIdentifier = com.openai.sky.dive` (dev build `com.openai.sky.dive.dev`); `SkydiveSupportsBackgroundLaunch / HostReturn / SettingsHelper / WorkspaceLaunch`.

### 2.3 Two engine backends (enum instrumentation)

`SkydiveSessionBackend`: `DRIVER` (WebSocket direct-to-engine), `TRANSCEIVER_NATIVE`, `TRANSCEIVER_APP`. The actual build uses the WebRTC Transceiver (signaling host `https+skydive-v1://chatgpt.com/realtime/sd`), while legacy `webSocket` / `WebSocketLog` debug views remain (`skydive.websocketLog.*`).

---

## 3. Authentication, account, and network endpoints

Key strings (all in the `Skydive` binary):

| Purpose | Value |
|---|---|
| ChatGPT login | Via `codex app-server` JSON-RPC: `account/login/start`, `account/login/completed`, `chatgptAuthTokens`, `configRequirements/read`; locates the bundled ChatGPT/Codex `codex-cli/bin/codex`; overridable with `CODEX_HOME` / `CODEX_CLI_PATH` |
| Account info | `https://api.openai.com/auth` (`chatgpt_account_id`), `https://api.openai.com/profile` |
| Usage/quota | `https://chatgpt.com/backend-api/wham/usage` (headers `ChatGPT-Account-ID`, `x-openai-codex-pricing-chooser`; parses `rate_limit_reached` and a dozen other enums + upgrade link) |
| Primary engine discovery | `https://chatgpt.com/backend-api/tbo/primary` (`X-OpenAI-Product-Sku`); “primary dot” cache at `Library/Caches/PrimaryDots`, `PrimaryDotCache`, `main_dot_unavailable / dot_lookup_*` |
| WebRTC signaling | `https+skydive-v1://chatgpt.com/realtime/sd` (custom URL scheme pointing at the HTTP signaling service); `X-Skydive-Preview`, `X-OpenAI-Authorization`, `OAI-Client-Version`; UA `Skydive/1.0 (macOS)` |
| Feedback | `POST https://chatgpt.com/backend-api/conversation/voice/skydive/feedback/complete` |
| Analytics | Statsig: `https://featureassets.org/v1/initialize`, `https://prodregistryv2.org/v1/rgstr`, `http://127.0.0.1:7009/v1/rgstr`, key `client-4tjXAa3NEEmwFtPmk4Zu5DP0IIw4MkYkgwZvjcHh2FC`, `https://ab.chatgpt.com` |
| Account entitlement | “Your ChatGPT account does not have Skydive access yet.” / “Could not verify Skydive access.” |

> Conclusion: Skydive **has no login system of its own** and depends entirely on the account already logged in to ChatGPT.app / Codex CLI. The token is sent to signaling as `X-OpenAI-Authorization` (error text: “Use the credential by itself, without spaces or the 'Bearer' prefix.”). `EngineStore` also supports multi-profile/multi-connection/round-robin/`tokenCommand` (`skydive.preference.*`, `tokenCommand`).

---

## 4. Real-time session protocol (core)

### 4.1 WebRTC channels

- Library: `LiveKitWebRTC.framework` (official WebRTC wrapper, with forced field trials such as `WebRTC-ForceDtls13`)
- Media tracks: **Opus audio + H.264 video** (`H264AnnexBSamples`, Annex-B format); negotiation failure message: “Cannot negotiate Opus and H.264.”
- DataChannel: carries control events; identity/protocol string `Skydive/1.0 (macOS) SkydiveEvents/1`
- Signaling flow (reconstructed from error/state strings):
  1. `prepareSignalingHost` → `https+skydive-v1://chatgpt.com/realtime/sd`
  2. Send WebRTC offer to server (>10 MiB: “The Skydive offer exceeds the 10 MiB limit.”); STUN BINDING to the Transceiver completes a **WebRTC reservation** (`WebRTCReservation`, “Skydive WebRTC reservation v1”, rejection codes `oversized / invalid_json / invalid_event`)
  3. Receive answer (“Used the reserved WebRTC answer.”, “Transceiver rejected the WebRTC offer (HTTP …)”)
  4. Open DataChannel → wait for `session.created` (timeout: “Timed out waiting for Skydive session.created.” / “Skydive closed before session.created.”)
  5. After connection, run `session.state_snapshot` / `session.history` to restore tasks and history; `session.created` must match the answer
- Transport limits: single event ≤ 65,536 bytes; input ≤ 8,192 UTF-8 bytes; bootstrap session ≤ 8 MiB; history event ≤ 64 KiB; task snapshot ≤ 7 MiB; history attachments ≤ 32 MiB; attachment chunk ≤ 8 MiB
- Disconnect reasons: `client_closed / expired / protocol_error / server_closed`; close code/reason written to WebSocketLog
- `{"type":"audio_clear"}`: DataChannel clears current audio (barge-in/cache clear)
- WebRTC stats: `selectedCandidatePairId`, `remote-inbound-rtp` (`retransmittedPacketsSent`, `totalPacketSendDelay`, `availableOutgoingBitrate`, `currentRoundTripTime`, `dataChannelIdentifier`)

### 4.2 Event types (server ↔ client, `session` namespace)

All event type enums read directly from binary strings:

**Streaming conversation/reasoning**
`session.created`, `user_text`, `assistant_text`, `reasoning`, `command`, `command_result`, `observation`, `image_header`, `system_prompt`

**Input receipts/confirmation**
`computer.input.nack`, `computer.commands`, `computer.command.results`, `computer.label.updated`, `computer.safety.started`, `computer.safety.finished`, `computer.inspect.started`, `input.text.append`, `tool.result.submit`, `input_video_capture_ntp_ms`, `observed_at_ntp_ms`

**State/tasks**
`state_snapshot`, `state_checkpoint`, `session.state_snapshot`, `session.history`, `updates`, `outcome`, `explanation`, `task.activate`, `task.dismiss`, `task.finish`, `update`, `chunk`, `state_revision`, `submission_id`, `label_id`, `check_id`, `call_id`

**Annotations**
`annotations.clear`, `canvas`, `canvas.list`

**Memory/attachments (chunked transfer)**
`memory.attachment.request`, `memory.attachment.unavailable`, `memory.attachment.chunk`, `memory.history.request`, `memory.history.page` (fields `transfer_id / attachment_id / index / count / data / origin_revision / page_index / chunk_index / chunk_count / event_id / stream`)

**History paging/retention**
`memory.history.request` → `memory.history.page`, fields `last_update_id / retention_days / remaining_items / last_item_sequence / media_type / byte_count / kind / task_ids / expires_at / attachments`

**Event envelope fields**
`type / event_id / client_event_id / batch_seq / command_id / command_type / command_instructions / command_result / metrics / engine / input_tokens / output_tokens / frame_id / history / window_index / session / outcome / explanation / error / code / message / delivery / reasoning_effort / client_monotonic`

Telemetry/debug events: `skydive_v1_event`, `telemetry.report`, `display_to_reply_ms`, `capture_to_first_accepted_token_ms`, `offer_to_data_channel_open_ms`, `data_channel_open_to_session_created_ms`, etc. (`EngineStatistics` / `WebSocketLog`).

### 4.3 Engine/model configuration

- Models: server delivers `startupModels` (local defaults show `sd-fast` = Default, `sd-ultrafast` = Fastest, “Drains usage up to 10× faster”)
- Reasoning effort: `xlow / low / medium / high / xhigh / 2xhigh`
- Session parameters: `contextWindow`, `skydive.temperature`, `skydive.modelReplyTimeout`, `skydive.contextResetPercent`, `skydive.stopContinuations`, `systemPrompt`, `commandSyntax`, `taskLimits`, `systemPromptTemplateSHA256`

---

## 5. The model-issued command language (DSL parsed/executed on-device)

One command per line; `release` clears all held-key/mouse state. Full command vocabulary (from `DesktopControl` assertion strings):

| Category | Command / syntax |
|---|---|
| Pointer | `move X,Y`, `move X,Y [SPEED]`, `moveX,Y` (relative with `+`/`-`), `click` (optional left/right/middle), `drag`, `scroll DY` / `scroll DY,DX`, `mouse` button `hold/release` |
| Keyboard | `press <key>`, `hotkey <combo>`, `text <literal text>` (“Use release before text when any keys or modifiers are held.”) |
| Waiting | `sleep` / `sleep<ms>`, `wait TIMESTAMP`, `inspect` (no argument) |
| Session control | `stop`, `hangup`, `release`, `confirm MILLISECONDS X,Y`, `confirm.cancel` |
| Annotation drawing | `fill`, `line`, `polyline`, `canvas`, `canvas.list`, `platter X1,Y1,X2,Y2 [tint COLOR] [radius N] [id NAME]`, `text1 [COLOR] [SIZE] X,Y:TEXT`, `pen2..pen7`, `bg on/off [COLOR]`, `bg move [@SPEED] X,Y`, `bg down/up`, `erase`, `selection copy/cut/paste [X,Y]`, `@1..@10000` speed (pens/bg/erase), `up [X,Y]`, `down` |
| Tasks | `task.activate`, `task.dismiss`, `task.finish` |
| Capability toggle | `symbolic_hotkeys` (`spotlight / mission_control / show_desktop / screenshot / space_left / space_right / focus_* / toggle_*` and other macOS symbolic shortcuts) |

Coordinate semantics:
- The model sees **picture pixel coordinates** (`100 picture pixels span …`); desktop point coordinates are only used for pointer reporting/display bounds
- Multi-display: the model's picture is a layout of a large image (the display under the current pointer) plus thumbnails; `moveX,Y` into the large image switches displays (`Switched displays on the current video track.`); each display has its own drawing layer
- Movement speed presets: `deliberate / balanced / fast` (calibrated locally with logarithmic time curves; explicit `SPEED` = distance/speed); remote drags support waypoint interpolation
- Injection pacing/quiet periods: `skydive.textEventMilliseconds`, `pointerQuietPeriodMilliseconds`, `keyboardQuietPeriodMilliseconds`, `clickQuietPeriodMilliseconds` (ClickPacing/KeyPacing); physical-input interruption (`PhysicalInputMonitor`, `UserInputInterruption`)
- Safety confirmation: `confirm` / “Checking this action for safety” / “Action blocked by auto-review” / `computer.safety.started/finished` (review can be dismissed by click/key/`confirm cancel`)

Execution implementation:
- `VirtualInput` + `VirtualInputRouter` + `DesktopInput` + `DesktopText` + `IOHIDMouse`
- Two pointer injection backends: `CGEvent` (default) and `IOHIDPostEvent + HID Manager` (setting `relativeMouseMethod: cgEvent / ioHIDPostEvent / ioHIDManager`, used for Pointer Lock games)
- Keyboard: CGEvent virtual key codes + modifier flags; `SecureInputFocus` borrows focus for `Secure Input`; falls back to `text` when the keyboard layout is unsupported; `BorrowedFocusNotifications`, `KeyWindowTracker`, `SyntheticAppFocusEnforcer` manage focus
- Cursor: `SystemCursor` (hide/restore system cursor, native hide), `PointerController` (synthetic mouse events, click-through window), `SharedControlCursors`/`SkydiveCursorView` (draws the “model cursor” on screen), `PointerPassthrough`

---

## 6. Capture pipeline (screen + audio)

### 6.1 Screen video (observed types + strings)

- `ScreenCaptureKit` (`SCStream`, `SCContentFilter`, `SCStreamConfiguration`, `SCStreamOutput`) + `VideoToolbox` (`VTCompressionSession`, `CVPixelBufferPool`) + `AVFoundation`/`AVAssetWriter` (optional recording to disk)
- `DesktopVideo`: `pictures`, `samples`, `displayComposition`, `thumbnailCapture(/Sources/Settings/Batch/Epoch)`, `modelCadence`, `preparedTransceiverEncoder`, `outputsRawFrames`
- Two video streams:
  1. **Main picture → model:** the current display (follows the pointer by default; can be pinned via `singleDisplay` / `displayUUID`); optionally composites the “model cursor” (`Composite Cursor` / `skydive.compositeVideoCursor`)
  2. **Thumbnails** (multi-display/peek): `thumbnailCapture`, `PrimaryDots` cache
- Encoding: H.264 Annex-B (`H264AnnexBSamples`, `profile-level-id`/`packetization-mode`/`level-asymmetry-allowed`); HEVC supported (`h264`/`hevc`, `Skydive.TransceiverFrameRenderer`, “Remote supports H.264 or H.265”)
- Settings: `capture size`, `skydive.displayFrameRate` / `skydive.fpsCap`, `skydive.videoQuality` (default 1.00), `skydive.includeSkydiveUI` (“Let the model see Skydive's UI”), `skydive.saveVideo`/`videoFolder`, `skydive.recordingRotationMinutes`/`recordingTrailingSeconds`, `skydive.drawingDiagnosticsEnabled`
- Performance protection: video frame queue, `DisplayFrameFence` (frame fence), “Local video encoding cannot keep up. Choose a lower FPS.”
- Timestamps: `webrtc_frame_timestamp_ns`, `estimated_video_capture_ntp_ms`, `input_video_capture_ntp_ms`, `input_video_queued_ts`, `engine_request_start_ts`, `engine_first_token_received_ts`, `input_frame_injected_ts`, `frame_completed_ts` (end-to-end latency instrumentation)

### 6.2 Audio

- 48 kHz stereo PCM (“Skydive audio requires 48 kHz stereo PCM.”) → **Opus** (`opus`, `_opusPacketMilliseconds`, `audioEncoding`)
- Three sources:
  - Microphone (`DefaultMicrophone`, `LauncherMicrophone`, `MicrophoneMeter`: FFT ~2048 envelope + noise-floor estimation driving the Blossom animation)
  - System audio (`sendSystemAudio`, `systemAudioVolume`, `saveSystemAudio`, `ScreenAudioMixer`, `DesktopModelAudio`)
  - Feedback voice cues (`playVoiceCue`, `voiceStartPrompt`, `voiceStopPrompt`, `VoiceSounds/*.m4a`, `DeadAir.m4a`)
- `DesktopAudio` state machine: `pendingAudioClear`, `rawAudioStartsAt`, `audioWindowSeconds`, `audioLevels`, `modelMicrophone`, `microphoneMuted`, `microphoneResumedAt`, `submission`
- Barge-in/interruption: bidirectional voice (`bidi_*` telemetry: `bidi_listening_ms`, `bidi_user_stop_count`), `Escape pressed twice`, `Stop shortcut pressed`; physical user input interrupts the model reply and `release`s all keys

---

## 7. State, tasks, and persistence

Directory: `~/Library/Application Support/com.openai.sky.dive/Tasks/<account-hash>/primary.sqlite3` (53 MB + WAL; one directory per account)

`primary.sqlite3` schema (full SQL remains in binary strings):
- `state(singleton, revision, last_update_id, last_digest, writer_epoch, next_task_id, import_id, import_started, last_receipt_id, last_receipt_revision)` — optimistic concurrency revision + writer fencing
- `pending(sequence, id UNIQUE, kind, payload BLOB, accepted)` — outbox: `kind='submission' | 'intent'` (`$.action = resume / activate / dismiss …`)
- `tasks(id, record BLOB, wire_bytes)` — task record JSON (`state`: active/queued/done, `submission_id`, `last_accessed`, `created`, priority order)
- `files(id, owner_task_id, revision, ciphertext, wire_bytes)` + `file_task_refs` / `file_item_refs` — task files, **ciphertext stored on disk**
- `history_items(id, kind, created, expires_at, revision, record)` / `history_blobs(id, item_id, media_type, byte_count, sealed)` / `history_session(singleton, number, id, confirmed, activity, writer_pid, writer_process)` — conversation history/media (`image/jpeg`, `audio/wav`), expiration via `retention_days`, `sealed` encryption
- `rtc_reservation(singleton, id, pid, encrypted)` — **multi-instance mutex**: only one Skydive session per account (“Another Skydive session is using this account's tasks.”)
- Retention policy: `skydive.taskRetentionDays`, recursive CTE cleanup of old tasks/orphaned files; `tasks+files` bootstrap ≤ 7 MiB

Also:
- `~/Library/Group Containers/2DC432GLL2.com.openai.sky.Skydive/Library/Application Support/LocalInputStatistics/activity.sqlite3` — local input statistics (hourly `clicks/drags/scrolls/keyPresses/characters/words/activeSeconds/millimeters`)
- `~/Library/Application Support/com.openai.sky.dive/Tasks/...` and `primary.sqlite3-shm/wal`
- `~/Library/Logs/Skydive/Drawing` (optional drawing diagnostics screenshots, ≤ 64 MB); `~/Documents/Skydive` (saved video/audio)

Sync protocol highlights:
- Client/server `state_revision / submission_id / update_id / base_revision` incremental updates; conflict codes `revision_conflict / task_state_conflict / unsupported / malformed`
- History paging: `memory.history.request` → `page` (`origin_revision`, `page_index`, `chunk_index`, `chunk_count`)
- Attachment chunks: `memory.attachment.request` → `chunk` (`transfer_id`, `attachment_id`, `data`)
- Task system v2: “Skydive v1 manages tasks on the server.” vs “This connection uses legacy tasks.”; `SessionTasks` also has a `LegacySessionTasks` compatibility path
- Client-side `ContextJournal` / `ContextWindowHistory` / `ContextItemStore`: window context, history entries (in SQL: `context_inputs / context_input_media / context_windows / context_items / history_entries / history_tasks / note_files / task_meta`, etc., v1 legacy DB)

**Notes/memory:** `SkydiveNotesWindow`, `note_files(task_id, path, contents, touched)`, `skydive.notesPerTask / wordsPerNote / permanentMemoryWords / notesAlwaysOnTop`; the model can read/write task note files (VFS paths such as `notes.md`, `task1/notes.md`, with `*** Begin Patch` patch syntax).

---

## 8. Remote Mac (RemoteDesktop)

- Treats another Mac as a controlled endpoint: a local window shows the remote screen and sends keyboard/mouse back
- Protocol: `Skydive RemoteScreen v2` (MessagePack frames: `Truncated MessagePack / Invalid map size / …`); video is an **MP4 fragment with sample description** (fMP4: `tfhd`, `moof`, `mdat`…), H.264/H.265, played with `AVAssetWriter`, at most one audio track
- Pairing: `Invalid remote pairing code.` + `TLS exporter` (`EXPORTER-RemoteScreen-pair-v1`), pairing timeout, connection method `connect(_:pairing:address:)`
- Remote input: `RemoteInputExecutor` (when `isLocal=false` routes through backend/receiver; keyboard accepts keycodes only, non-ASCII uses `text`; `mouse_button_hold/release`)
- UI: `RemoteDesktopWindow` (fullscreen/always-on-top/mute `skydive.remoteAlwaysOnTop`, `skydive.remoteQuality` ≥ 64 px, `skydive.selectedRemote`, `skydive.remotes.v1` persisted records)

---

## 9. UI / experience layer (interactions most worth copying)

- **Launcher panel** (`LauncherPanel : ComposerPanel : NSPanel`): non-activating panel that can become key window; drag, snap, click-through, focus ring, hotkey summon; input field (`LauncherTextEditor`, supporting `selectReasoning:`, undo, pasteboard, marked text, voice)
- **Dynamic Island / capsule Composer**: `ComposerModel` (`_voiceFormChanged`, `_glassForm`, `_microphoneHint`, `_microphonePressed`, `_workingPill`, `_activityPlatter`, `_guardianCheck`) + **Metal rendering** (`BlossomMetalRenderer/View/Surface/Motion/Timing`, `FlightRenderer/GlassView/Pigment`, `ComposerFlight` — spring animation flying in from the Dock icon; `GlassDockTile` overlays the Dock using private `DockArtwork-26-1.plist`)
- **Sound-driven Blossom orb**: `BlossomMetalSurface` / `BlossomTiming` (`speakingThreshold`, `noiseRiseDuringSpeech`, `fftWindow`, `meterAttack/Release`, `idleThreshold`, `fadeIn/Out`), with `MicrophoneMeter` computing the FFT envelope
- **On-screen annotation layer**: `DesktopDrawingOverlay` + `DesktopCanvasWindows` (multi-display transparent windows, mouse click-through); `InkTracking/InkMotion/InkPlayback` support pen/highlighter/eraser/text/platter glass card/selection copy-paste, with `PlatterGlassView` glass effect
- **Onboarding**: `SkydiveOnboarding` (step state machine + permission flow `SkyPermissions` + shortcut setup + 5 practice tasks: video search / flyer annotation / expense form / calendar / podcast editing; `OnboardingRenderers` renders receipt/parachute animations with Metal)
- **Diagnostics window**: `WebSocketLogWindow` (session log, raw messages, command/reasoning filters, acknowledged commands, command latency, RTT/available bandwidth, token statistics, Clear memory, Show Session Log in Finder); developer settings (engine selection / `ConnectionTable`, model/input, recording, drawing diagnostics, HUD, reporting)
- Global hotkeys for default summon + stop key (`skydive.shortcut` / `stopShortcut`; exclusive CarbonHotKey registration, conflict message “That shortcut is already used for …”)

---

## 10. Important defaults / preference keys (useful as a settings-panel map)

`skydive.*` (62 keys): `audioSampleRate`, `audioWindowSeconds`, `opusPacketMilliseconds`, `nativeMic`, `nativeMicShortcut`, `microphoneVolume`, `sendSystemAudio`, `systemAudioVolume`, `saveSystemAudio`, `saveVideo`, `videoFolder`, `saveVoiceAudio`, `recordingRotationMinutes`, `recordingTrailingSeconds`, `displayFrameRate`, `compositeVideoCursor`, `includeSkydiveUI`, `videoQuality`, `remoteQuality`, `selectedRemote`, `remotes.v1`, `remoteAlwaysOnTop`, `displayUUID`, `singleDisplay`, `contextWindow`, `contextResetPercent`, `modelName`, `modelSpeed.*`, `modelReplyTimeout`, `temperature`, `reasoning`, `showReasoningEffort`, `launcherInput`, `launcherShortcut`, `launcherHistory`, `launcherText`, `opensWithVoice`, `shortcut`, `stopShortcut`, `virtualKeyboardInput`, `virtualMouseInput`, `textEventMilliseconds`, `pointerQuietPeriodMilliseconds`, `keyboardQuietPeriodMilliseconds`, `clickQuietPeriodMilliseconds`, `drawingDiagnosticsEnabled`, `rasterSpeedMultiplier`, `rasterSmoothingAmount`, `disabledInkTools`, `stopContinuations`, `keepSessionWhenComposerHidden`, `composerTopOffset`, `notesAlwaysOnTop`, `notesPerTask`, `wordsPerNote`, `permanentMemoryWords`, `taskRetentionDays`, `sendSystemAudio`, `showInputStatusHUD`, `showDeveloperSettings`, `developerGroup`, `transceiverTelemetry`, `websocketLog.*`, `onboarding*`, `pendingScreenPermissionRestart`, `startWithChatGPT`, `startupModels`, `backit`…

---

## 11. Building your own: suggested implementation blueprint

### 11.1 Core loop to replicate (MVP)

```
[Global hotkey / voice wake]
   → Launcher overlay (type text or push-to-talk)
   → Capture: ScreenCaptureKit main-screen frames + AVAudioEngine mic/system audio
   → Encode: VideoToolbox H.264 Annex-B (adaptive 1-10 fps) + Opus 48k stereo
   → Transport: WebRTC (LiveKitWebRTC or native libwebrtc; JSON events over DataChannel)
   → Server: VAD/ASR + visual reasoning + TTS + tool calls (generate command text)
   → Client: parse commands (click/drag/scroll/press/hotkey/move/text/wait/stop)
         → inject via CGEvent / IOHIDPostEvent + read AX
         → upload new screenshot (turn-based loop)
   → Result presentation (on-screen annotation overlay + voice playback)
```

### 11.2 Technology choices (side-by-side breakdown)

| Layer | Skydive approach | Recommendation for a faster build |
|---|---|---|
| UI | AppKit + SwiftUI mixed, custom Metal glass/Blossom, private Dock plist | SwiftUI MenuBarExtra + NSPanel; start with `NSVisualEffectView`, add Metal Blossom shaders later |
| Global hotkey | CarbonHotKey + separate LaunchAgent (XPC) | Start with Carbon hotkeys (no helper); extract a helper only when “works after quit” is needed |
| Screen capture | ScreenCaptureKit → CVPixelBuffer → VTCompressionSession → Annex-B | Same; capture only main screen + thumbnails, cap FPS, control resolution and queueDepth via `SCStreamConfiguration` |
| Audio | 48 kHz stereo PCM → Opus; system audio via ScreenCaptureKit audio | Start with microphone only (AVAudioEngine tap), add system audio later |
| Transport | WebRTC + custom JSON protocol (`SkydiveEvents/1`) | **For MVP use WebSocket + JPEG frames (1-2 fps)** to validate UX; move to WebRTC (media tracks + DataChannel) when low latency matters |
| Reasoning | OpenAI server (`sd-fast/sd-ultrafast`) | Use any VLM (GPT/Claude/Gemini/local) for “screenshot → JSON commands”; streaming ASR+TTS for voice |
| Injection | CGEvent + IOHIDPostEvent dual backends; Accessibility permission | CGEvent is enough; always implement permission checks and guidance via `CGPreflightScreenCaptureAccess/CGPreflightPostEventAccess` |
| State | Bidirectional revision-based SQLite tasks/history/notes | Local SQLite (GRDB) + single writer; skip cloud tasks initially, keep session history and memory |
| Annotations | Transparent multi-layer windows + vector ink playback | Start with `click highlight + cursor + text label`; add full ink later |
| Safety confirmation | `confirm` command + automated safety-review events | Add a confirmation mode before high-risk actions (Enter/Save/Delete) |

### 11.3 Key difficulties (pitfall list from reverse engineering)

1. **Coordinates must be unified:** the model sees picture pixels; the desktop is in points; Retina 2x, multi-display, and scaling easily misalign → maintain a `picture pixels ↔ desktop points` conversion table (Skydive explicitly states `100 picture pixels span …` in its system prompt).
2. **Input injection must support “holding”:** drag/selection/multi-key chords cannot always be press-and-release; maintain held keys/mouse state and require the model to explicitly `release` (error text repeatedly says “Use release before…”).
3. **Physical input interruption:** the moment the user touches the machine, interrupt model actions and release held keys (`PhysicalInputMonitor` + `UserInputInterruption`).
4. **Permissions are the biggest drop-off:** Screen Recording only takes effect after restarting the process (Skydive even ships the `--skydive-after-tcc-restart` flag and `tccutil reset` handling); onboarding must cover Accessibility, Input Monitoring, and Microphone too.
5. **Focus/keyboard contention:** Skydive solves “clicking the panel steals focus from the target app” with `SecureInputFocus`, `BorrowedFocusNotifications`, `KeyWindowTracker`; avoid focus stealing with a non-activating panel + custom `canBecomeKeyWindow`.
6. **WebRTC details:** requires SCTP DataChannel, DTLS, ICE/STUN reservation, offer size limits, Opus 48k, and H.264 Annex-B packetization (`packetization-mode=1`).
7. **Latency instrumentation:** honestly measure capture→encode→network→TTFT→inject, timestamping every serial stage (see 6.1).
8. **Multi-display strategy:** support the main display first, then adopt the “big image + thumbnails” display-switching scheme.

### 11.4 Suggested next steps

1. Choose scope: macOS-only (Swift/AppKit) or cross-platform (Electron/Tauri + native helper)
2. Build a minimal POC: global hotkey → overlay input → capture main screen → call VLM for `{"commands":[...]}` → inject `click/move/press/text` via CGEvent → capture again to confirm
3. Define protocol v0 (JSON over WebSocket) and freeze the command language first (you can reuse the vocabulary in Section 5 directly)
4. Then add WebRTC + voice, task system, screen annotations, and remote control

---

## Appendix A: REA environment used

- REA upgraded to `rea-agents@7.1.0` (Node `>=26.12.1`; this machine used `/opt/homebrew/opt/node@26/bin/node` 26.13.1; system default Node 22.23.2 fails the engine check)
- Skill updated: `/Users/aezi/.agents/skills/reverse-engineer-anything` (v63, 285 tools)
- pi registration: `/Users/aezi/.pi/agent/mcp.json` contains the `rea` MCP entry (usable after restarting pi)
- Local engine: Hopper Disassembler 6.6 (available); Ghidra/IDA/JADX/Kuna not configured
- Reproduction commands (remember to add Node 26 to PATH):
  ```bash
  export PATH=/opt/homebrew/opt/node@26/bin:$PATH
  npx -y rea-agents@7.1.0 analyze /Users/aezi/.codex/skydive/Skydive.app --json
  npx -y rea-agents@7.1.0 inspect-native-dispatch-metadata \
    /Users/aezi/.codex/skydive/Skydive.app/Contents/MacOS/Skydive --json
  ```

## Appendix B: Sample file inventory

```
Skydive.app/Contents/
├─ MacOS/Skydive                      18 MB arm64, stripped Swift main binary
├─ Frameworks/LiveKitWebRTC.framework   WebRTC + Opus/H264/DTLS/SCTP
├─ SharedSupport/SkydiveHelper.app     global-hotkey XPC LaunchAgent
├─ Library/LaunchAgents/SkydiveHelper.plist
├─ Resources/Skydive_Skydive.bundle    assets: Shaders(Blossom/Canopy/Receipt), VoiceSounds,
│                                      SkyDiveWelcome.mov, PracticeVideo.mp4, artwork
├─ Resources/SkydiveAppIcon.icns, DockArtwork-26/27-*.plist, SubmittedInk.metallib
└─ Resources/SkyPermissions.bundle     permission-panel assets
```
