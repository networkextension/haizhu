# ClawAI

> Local-first, OS-aware AI assistant. Reads real macOS system state and explains it like a senior Unix engineer.

**Status**: v0.1 skeleton — Phase 0 + Phase 1 (Explain) implemented, Phase 2/3 stubs in place.

## What it does

Three capabilities, no more:

1. **Explain** — paste output of `lsof / ps / netstat`, get a plain-English explanation + anomaly flags.
2. **Diagnose** — pick a symptom ("network slow", "wireguard flapping"), ClawAI collects the relevant snapshot and tells you what's wrong.
3. **Suggest** — get a command card with explanation, risk score, and rollback. **Never auto-executes.**

Everything runs locally. No cloud. No telemetry.

## Build & run

```bash
swift build       # first build pulls MLX + swift-transformers, takes a few minutes
swift run ClawAI
```

Tests (ClawAICore only — no MLX pull):

```bash
swift test
```

Requires macOS 14+, Swift 5.9+, Xcode 15+.

## Running with a real local model

ClawAI uses [yarshure/mlx-swift-examples](https://github.com/yarshure/mlx-swift-examples), a fork of
mlx-swift-examples whose `LLMModelFactory` is patched to load models from disk
first instead of reaching out to Hugging Face. With the fork, pointing
`ModelConfiguration(directory:)` at a local folder gives you fully offline
inference.

**Supported model formats**: any MLX-quantized LLM directory that contains
`config.json` + `*.safetensors` + `tokenizer.json` (what `mlx-community` publishes).

**Recommended default**: `mlx-community/Qwen2.5-1.5B-Instruct-4bit` (~900 MB,
fits on any Apple Silicon, fast first-token). Step up to 7B once you have
the disk and want better quality.

**Model discovery order** (first match wins):

1. `CLAWAI_MODEL_PATH` environment variable
2. `~/Models/ClawAI/<first valid subdirectory>`
3. `~/Documents/huggingface/models/mlx-community/Qwen2.5-1.5B-Instruct-4bit` ← default
4. `~/Documents/huggingface/models/mlx-community/Qwen2.5-3B-Instruct-4bit`
5. `~/Documents/huggingface/models/mlx-community/Llama-3.2-3B-Instruct-4bit`
6. `~/Documents/huggingface/models/mlx-community/Phi-3.5-mini-instruct-4bit`
7. `~/Documents/huggingface/models/mlx-community/Qwen2.5-7B-Instruct-4bit`

If none is found, ClawAI falls back to `MockLLMRunner` (offline canned demo)
and the sidebar footer shows "Mock LLM (offline demo)".

**Quick start with Qwen2.5-1.5B-Instruct-4bit**:

```bash
# Option A: drop the model into ~/Models/ClawAI/
mkdir -p ~/Models/ClawAI
# download from https://huggingface.co/mlx-community/Qwen2.5-1.5B-Instruct-4bit
# into ~/Models/ClawAI/Qwen2.5-1.5B-Instruct-4bit/
#   config.json, tokenizer.json, tokenizer_config.json, model.safetensors, ...

# Option B: explicit path
export CLAWAI_MODEL_PATH=/path/to/Qwen2.5-1.5B-Instruct-4bit
swift run ClawAI
```

On first launch the model is warmed in a background task so the first user
click is fast. The sidebar footer shows `MLX · <folder-name>` once loaded.

## Architecture

```
SwiftUI App (Sources/ClawAI)
        ↓
ClawAICore (Sources/ClawAICore)
  ├─ Collector    — ShellRunner, ProcCollector (whitelisted commands only)
  ├─ Normalizer   — LSOFParser, PSParser, NetstatParser → JSON snapshot
  ├─ LLM          — LLMRunner protocol, MockLLMRunner, PromptBuilder
  └─ Models       — Snapshot, Suggestion, RiskLevel
```

The `LLMRunner` protocol makes the LLM backend pluggable. Ship with `MockLLMRunner` for demos; swap in an `MLXLLMRunner` (real inference) as a drop-in replacement.

## Safety

- Shell commands are **whitelisted** (`ShellRunner.allowedCommands`). No arbitrary exec.
- Suggest cards are copy-only. ClawAI never runs the suggested commands for you.
- No network I/O in the core pipeline.

## Layout

```
Sources/
  ClawAI/          # App target: SwiftUI entry, views, view models
  ClawAICore/      # Zero-dep library: collectors, parsers, LLMRunner protocol,
                   # MockLLMRunner, prompts, pipeline facade
  ClawAIMLX/       # MLX-backed LLMRunner (depends on yarshure/mlx-swift-examples)
Tests/
  ClawAICoreTests/ # Parser + response parser + mock LLM tests
```

## Roadmap

See [DEVPLAN.md](DEVPLAN.md). Current cut: Phase 0 骨架 + Phase 1 Explain loop. Phase 2/3 are wired up as placeholder views and ready to implement against the same core.
