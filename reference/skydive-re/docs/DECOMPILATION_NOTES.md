# Skydive Main Binary — Full Decompilation Notes (Hopper / REA 7.1.0)

- Target: `Skydive.app/Contents/MacOS/Skydive` (Mach-O arm64, no symbol table, SHA-256 `c6dfa0ab…dcf172`)
- Tooling: REA 7.1.0 `decompile-all` (provider: Hopper Disassembler 6.6, analysis profile `28533a62…`)
- Coverage: Hopper identified **83,964 procedures** and **83,961 pseudocode files** were exported; the remaining 3 procedures received null pseudocode from Hopper (see below)
- Named results: **434 Objective-C methods** were mapped to real class names + selectors (see [`NAMED_OBJC_METHODS.md`](NAMED_OBJC_METHODS.md))

## Output layout (analysis workspace)

```
decompiled/
├─ functions/                 83,961 .c files, named by function address (0x100002c28.c …)
├─ functions-index.jsonl      one JSON record per line: address / name / bytes / ObjC class+selector (if any)
├─ decompile-index.json       REA official index (including verification data for the trailing 33,120 functions)
├─ decompile-journal.jsonl    REA export journal
└─ README.md                  these notes

decompiled-named/             434 Objective-C methods renamed using real class name + selector
├─ methods/*.c
└─ INDEX.md                   class / method / address / file lookup table
```

> This public repository ships the written results only. The bulk `.c` pseudocode files stay in the local analysis workspace to keep the repository small and limit redistribution of derived code.

## Multi-binary coverage

| Binary | Hopper functions | Pseudocode exported | Notes |
|---|---:|---:|---|
| `Skydive` (main app) | 83,964 | 83,961 | 3 null addresses (see below) |
| `SkydiveHelper` (XPC LaunchAgent) | 1,218 | 1,218 (100%) | 14 Objective-C methods named |
| `LiveKitWebRTC.framework` | 24,279 | 24,270 | 8 not exported (3 crashes/null + 5 null) |
| LiveKitWebRTC SVE functions | 111 | — | Real ARM64 disassembly; Hopper crashes on SVE |

Additional artifacts in the local analysis workspace (not included in this docs-only repository):

- `decompiled-helper/` — all 1,218 SkydiveHelper pseudocode files + 14 named methods + index
- `decompiled-livekit/` — 24,270 LiveKitWebRTC pseudocode files + indexes + notes
- `sve-functions/` — 111 real ARM64 `objdump` disassemblies for SVE functions (Hopper crashed on them)
- `hopper-skipped/` — 3 real disassemblies for functions Hopper could not decompile
- `rea-reports/` — 12 REA reports (Info.plist, LaunchAgent/helper plists, binary hardening, dylib resolution, analyze overview, dispatch metadata)

### LiveKitWebRTC special handling

Hopper 6.6 segfaults when decompiling functions containing ARM SVE instructions (`ld1rb`, `ptrue`, `z0`, etc.). LiveKitWebRTC was therefore analyzed on a copy with **2,314 SVE instructions in 111 functions replaced by NOPs** (addresses and layout preserved). Those functions' pseudocode preserves control flow but lacks SVE arithmetic semantics; use the accompanying raw `.asm` disassembly for exact behavior. The NOP copy also merges one function boundary, so the function list is 24,278 vs 24,279 in the original.

### LiveKitWebRTC gaps (8)

| Address | Reason | Raw disassembly |
|---|---|---|
| `0x5c58bc` | 16.9 KB huge function; Hopper decompiler crashes | `hopper-skipped/0x5c58bc.asm` |
| `0x75edd0` | Hopper decompiler crashes | `hopper-skipped/0x75edd0.asm` |
| `0x762bdc` | Hopper returns null pseudocode | `hopper-skipped/0x762bdc.asm` |
| `0x15600`, `0x24237c`, `0x29da74`, `0x2d70bc`, `0x3c4cc4` | Hopper returns null (`no_pseudocode`) | inspect with `llvm-objdump` |

## Coverage gaps (3 main-binary procedures)

| Address | Hopper name | Reason |
|---|---|---|
| `0x10047c274` | `sub_10047c274` | Hopper returns null pseudocode (no function body; may be a thunk/data) |
| `0x1008f9590` | `sub_1008f9590` | Same as above |
| `0x10096a2ac` | `sub_10096a2ac` | Hopper returns null pseudocode (`no_pseudocode`) |

A follow-up single-procedure decompile (`rea decompile <binary> <address> --json`) also returned null results for all three addresses, confirming they have no recoverable pseudocode under this analysis profile.

## File format and usage

Each `.c` file starts with REA metadata comments (name / address / provider / limitations), followed by Hopper pseudocode. Example:

```c
// rea decompile_all
// name: sub_100255454
// address: 0x100255454
...
    r20 = *(r20 + r8);
    if (r20 != 0x0) {
        ...
        r0[0x7] = "Skydive app server confirmed session.created" - 0x20 | 0x8000000000000000;
        ...
    }
```

Notes:
- Hopper pseudocode preserves register-level operations (`r0`/`r19`/`var_*`); it is not compilable Swift source.
- Type names, ivar names, string literals, and selectors are preserved.
- Named Objective-C methods are often thin wrappers that tail-call an unnamed `sub_xxx`; for control-flow detail, combine `functions-index.jsonl`, string references, and call relationships.

## Common searches

```bash
# Find functions that reference a string
grep -rl "session.created" decompiled/functions/

# Find the address and file for a class/method
grep -i "virtualInput" decompiled-named/INDEX.md

# Look up by address / ObjC class
python3 - <<'PY'
import json
for line in open('decompiled/functions-index.jsonl'):
    r = json.loads(line)
    if 'SkydiveApplicationDelegate' in json.dumps(r):
        print(r)
PY

# Inspect a method directly
less decompiled-named/methods/Skydive.DesktopVideo__instance__stream_didOutputSampleBuffer_ofType_.c
```

## Key entry points / class addresses (excerpt)

| Role | Class | Entry address (see `NAMED_OBJC_METHODS.md`) |
|---|---|---|
| App launch/lifecycle | `Skydive.SkydiveApplicationDelegate` | `applicationDidFinishLaunching:` `0x100067988`; `applicationWillTerminate:` `0x100068f5c` |
| Global-hotkey helper | `Skydive.CompanionHelper` | `receiveReopen:reply:` `0x100032bbc`; `init` `0x100035798` |
| XPC link to helper | `Skydive.AgentLink` | `init` `0x10004ce70`; `helperStarted:` `0x10004d0a8`; `shortcutWithShow:` `0x10004e5dc` |
| Screen capture callback | `Skydive.DesktopVideo` | `stream:didOutputSampleBuffer:ofType:` (see index) |
| Launcher events/keyboard | `Skydive.LauncherPanel` | `sendEvent:` / `performKeyEquivalent:` (see index) |
| Dock glass tile | `Skydive.GlassDockTile` | `drawRect:` `0x100049aa0` |
| Session log window | `Skydive.WebSocketLogWindowController` | see index |
| Remote desktop window | `Skydive.RemoteDesktopWindow` | see index |
| Usage monitoring | `Skydive.SkydiveUsageLogger` / `SkydiveUsageMonitor` | see index |

All 434 named Objective-C methods are listed in [`NAMED_OBJC_METHODS.md`](NAMED_OBJC_METHODS.md). Pure Swift functions appear in `functions/` as `sub_<address>` and must be located via `functions-index.jsonl`, string references, and call graphs.
