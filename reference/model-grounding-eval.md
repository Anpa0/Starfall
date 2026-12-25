# Small open-weight VLM grounding eval — OpenRouter (2026-12-25)

Question: which small "local-class" (7–12B) open-weight vision model, served fast through
OpenRouter, grounds UI targets best for Starfall's agent loop?

## Method

- 8 target cases across 4 real screenshots (our own Starfall HUD/launcher/TextEdit/Calculator
  shots + one real Skydive launch frame):
  Calculator `8`, `=`, `AC` (e4.png); launcher field and mic icon (starfall-m2/launcher-open-v2.png);
  TextEdit font-family pop-up (d10.png); Skydive "Connecting…" pill and its stop dot (f_05.0.jpg).
- Prompt: "locate <target>. Reply with ONLY the normalized coordinate (0-1000, origin top-left)
  of the centre, formatted x,y". `reasoning: disabled`, temp 0, max_tokens 60.
- Ground truth read off the screenshots by hand; pass = prediction within the element's half-size
  tolerance (calc keys 20, field 75, mic 18, font popup 40, pill 45, stop dot 15 in 0-1000 units).
- Note: 0–1000 normalized coordinates are the convention VLMs ground in best; Starfall converts
  to screen points.

## Results (avg latency per call; pass/8 with element tolerance)

| Model | Size | Pass/8 | Mean err | Median err | Avg s | $ in/out per M |
|---|---|---|---|---|---|---|
| **qwen/qwen3.8-omni-flash** | omni, 1M ctx | **8/8** | 8.6 | **5.1** | 3.21 | 0.15 / 0.47 |
| **tencent/hy4.1-flash** | 12B active | **8/8** | **5.7** | 5.4 | 5.76 | 0.035 / 0.14 |
| qwen/qwen3.5-9b | 9B | 7/8 | 119.9 | 5.4 | 1.92 | 0.085 / 0.125 |
| qwen/qwen3-vl-8b-instruct | 8B | 6/8 | 223.1 | 5.8 | 2.67 | 0.25 / 0.75 |
| google/gemma-4-26b-a4b-it | 26B/3.8B active | 6/8 | 122.3 | 15.1 | 0.87 | 0.02–0.075 |
| nvidia/nemotron-3.5-super-vl | 12B-active MoE | 5/8 | 148.7 | 6.0 | 0.73 | 0.15 / 0.47 |
| google/gemini-2.5-flash-lite | proprietary ref | 3/8 | 354.1 | 427.9 | 1.56 | 0.10 / 0.40 |
| bytedance/ui-tars-1.5-7b | 7B GUI | 1/8 | 375.4 | 458.0 | 1.85 | 0.10 / 0.20 |
| google/gemma-3-12b-it | 12B | 1/8 | 184.5 | 223.4 | 0.77 | 0.05 / 0.15 |
| mistralai/ministral-8b-2512 | 8B | 1/8 | 225.8 | 236.4 | 1.62 | 0.15 / 0.15 |
| rekaai/reka-edge | 7B | 0/8 | 555.9 | 556.6 | 1.23 | 0.10 / 0.10 |

## Verdict

**Pick: `qwen/qwen3.8-omni-flash`** — 8/8 within element bounds, near-perfect median error
(5.1/1000 ≈ 6 px on a 1280-wide screenshot), 3.2 s avg, and it is omni-modal (text/image/audio/
video) which leaves room for the voice milestone. $0.15/$0.47 per M is still < $0.001 per step.

- Budget / latency option: `qwen/qwen3.5-9b` — 1.9 s, 7/8 (one bad miss on the launcher field).
- Highest raw precision: `tencent/hy4.1-flash` — 8/8, mean error 5.7, but ~5.8 s per call here.
- `google/gemma-4-26b-a4b-it` missed the launcher mic (pointed at the Claude input box at bottom
  left) and the TextEdit font popup in this run — it is fast and cheap but inconsistent.

## LFM3 / Omni note

Liquid AI has no vision/omni model on OpenRouter as of 2026-12-25: the catalog lists only
`liquid/lfm-3-1.7b` (text), its free variant, and `liquid/lfm-2.5-24b-a2b` (text). LFM3-VL /
LFM3-Omni are not hosted there yet. Available omni-modal alternatives on OpenRouter:
`qwen/qwen3.8-omni-flash` (tested above, won) and
`nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free` (untested, free).
