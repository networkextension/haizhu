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
swift build
swift run ClawAI
```

Tests:

```bash
swift test
```

Requires macOS 14+, Swift 5.9+, Xcode 15+.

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
  ClawAICore/      # Library target: collectors, parsers, LLM, models, prompts
Tests/
  ClawAICoreTests/ # Parser + prompt builder tests with fixtures
```

## Roadmap

See [DEVPLAN.md](DEVPLAN.md). Current cut: Phase 0 骨架 + Phase 1 Explain loop. Phase 2/3 are wired up as placeholder views and ready to implement against the same core.
