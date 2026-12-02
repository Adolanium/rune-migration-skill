<div align="center">

# Rune Migration

**Preserve the application. Replace the presentation technology.**

An [Agent Skills](https://agentskills.io)-compatible skill for migrating existing applications into native Rust applications powered by Anomaly's [Rune](https://github.com/anomalyco/rune) UI framework—without rewriting working backends, breaking data models, or losing hard-won functionality.

[![Agent Skills](https://img.shields.io/badge/standard-Agent%20Skills-0f172a?style=flat-square)](https://agentskills.io)
[![Target: anomalyco/rune](https://img.shields.io/badge/target-anomalyco%2Frune-2563eb?style=flat-square)](https://github.com/anomalyco/rune)
[![License: MIT](https://img.shields.io/badge/license-MIT-16a34a?style=flat-square)](LICENSE)

</div>

---

## Overview

**Rune Migration** is a portable, self-contained instruction set, technical reference pack, and verification protocol for AI coding agents (such as Hermes Agent, Claude Code, and Codex). It guides agents through inspecting an existing codebase, separating business logic from presentation code, designing an idiomatic Rune architecture, migrating in buildable vertical slices, and proving feature parity with Rune's headless verification tooling.

This skill targets the official [Rune](https://github.com/anomalyco/rune) framework as a general-purpose UI framework. It is **not** tied to any single application built with Rune, and it does not impose any application-specific architecture or brand theme onto your codebase.

> **Important:** This repository is a **skill**, not a standalone transpiler, CLI migration tool, or code generator. Because Rune is pre-release and evolves rapidly, the skill instructs agents to inspect the exact pinned `anomalyco/rune` revision before writing code.

---

## The Problem It Solves

Migrating a production application to a new native UI framework routinely fails in predictable ways when an agent dives straight into code:

- **Unnecessary full-stack rewrites** that throw away working Node.js, Python, Go, or Rust backends and introduce regressions across authentication, validation, and integrations.
- **Hallucinated APIs and broken dependency pins**, especially around Rune's pre-release `dev` revisions and required workspace `[patch.crates-io]` entries.
- **Big-bang UI rewrites** that leave the application unbuildable for days and quietly drop loading states, error recovery, keyboard shortcuts, and accessibility semantics.
- **Unverified "it compiles" handoffs** that mistake a rendered screen for real end-to-end functional parity.

Rune Migration encodes a disciplined, six-phase engineering methodology that prevents those failure modes.

---

## Migration Philosophy

> **Preserve the application. Replace the presentation technology.**

Existing applications encode years of accumulated domain rules, API contracts, database schemas, security controls, and user workflows. Adopting Rune as the presentation layer does **not** mean rewriting every other layer in Rust.

| Classification | What Belongs Here | Default Action |
|---|---|---|
| **PRESERVE** | Backend servers, business logic, domain models, database schemas, API contracts, auth/RBAC rules, background workers, security controls | Keep running intact; wrap or connect to them cleanly |
| **ADAPT** | State management, client routing, event/IPC bridges, lifecycle hooks, persistence & keychain adapters, OS integrations | Bridge onto Rune's state `S`, `rune::machine`, `Latest<T>`, `task`, and `AppHandle` |
| **REPLACE** | DOM/JSX rendering, CSS presentation, browser-only UI glue, obsolete Chromium desktop shells | Reconstruct with Rune `El` trees, Taffy layout, springs, and app-specific `Kit` tokens |

### Before & After Concept

```text
BEFORE (Example: Electron + React + Node.js API)         AFTER (Native Rune UI + Preserved Backend)
─────────────────────────────────────────────────        ──────────────────────────────────────────────────
┌───────────────────────────────────────────────┐        ┌────────────────────────────────────────────────┐
│ Chromium / Electron Shell (REPLACE)           │        │ Native Rune UI (Rust + Metal / wgpu)         │
│  ├── React DOM + CSS Views                    │  ───▶  │  ├── Plain Rust views & app-specific Kit theme │
│  ├── Client Store & Router (ADAPT)            │        │  ├── State S + rune::machine + AccessKit a11y  │
│  └── Preload / IPC Bridge (ADAPT)             │        │  └── Off-UI-thread client (Latest / task)      │
└───────────────────────┬───────────────────────┘        └───────────────────────┬────────────────────────┘
                        │ HTTPS / WS / SQLite                                    │ Same HTTPS / WS / SQLite
┌───────────────────────▼───────────────────────┐        ┌───────────────────────▼────────────────────────┐
│ Existing Backend, Data & Security (PRESERVE)  │  ───▶  │ Existing Backend, Data & Security (PRESERVE)   │
│  ├── Node.js / Python / Go / Rust Services    │        │  ├── Same Backend Services (untouched)         │
│  ├── Database Schemas & Local Data Formats    │        │  ├── Same Database Schemas & User Data         │
│  └── Auth, Validation & Integrations          │        │  └── Same Auth, Validation & Integrations      │
└───────────────────────────────────────────────┘        └────────────────────────────────────────────────┘
```

---

## Architecture & Progressive Disclosure

Following the [Agent Skills](https://agentskills.io) progressive-disclosure model, agents load only what their current migration phase requires:

1. **Always-indexed metadata (`SKILL.md` frontmatter):** Skill `name` and `description` so the agent discovers the skill only when migrating to Rune or verifying Rune parity.
2. **Core operational protocol (`SKILL.md` body):** Concise six-phase workflow, completion criteria, authoritative Rune inspection rules, and 12 non-negotiable safety guardrails.
3. **On-demand references (`references/`):** Loaded per phase—Rune architecture & built-vs-Target matrix, source-framework architectural mapping, large-repo workflow playbook, and headless verification commands.
4. **Structured deliverables (`templates/`):** Reusable Markdown templates for the architecture inventory, migration plan, and evidence-backed parity checklist.

---

## Migration Workflow

```mermaid
flowchart TD
    A["Phase A: Codebase Reconnaissance"] --> B["Phase B: Logic Preservation Classification"]
    B --> C["Phase C: Rune Architecture Design"]
    C --> V{"Pinned anomalyco/rune Rev & Risks Verified?"}
    V -->|"Yes"| D["Phase D: Incremental Implementation (8 Checkpoints)"]
    D --> E["Phase E: UI Reconstruction (Visual + Behavioral + A11y)"]
    E --> F["Phase F: Verification & Parity Audit"]
    F --> G{"All Parity Gates Evidenced?"}
    G -->|"Gaps or Regressions Found"| D
    G -->|"Verified & Documented"| H["Complete: Parity Checklist & Safe Cleanup"]
```

---

## Supported Source Technologies

The skill relies on architectural reasoning rather than brittle 1:1 widget translation tables.

**Prioritized source stacks:**
- **React** (SPAs, Next.js client surfaces, Vite/Webpack apps)
- **Electron** (Main + Preload + Chromium Renderer desktop apps)
- **TypeScript & JavaScript** web and desktop applications
- **Existing Rust UI applications** (`egui`, `iced`, `gpui`, `Slint`, `Dioxus`, `GTK-rs`)

**Extensible to:**
- **Vue** (including Nuxt client layers)
- **Svelte** (including SvelteKit client layers)
- **Tauri** (preserving Rust commands in-process while replacing the WebView UI)
- Other desktop and web applications with decoupled or extractable backends

---

## Installation

Install the skill into your coding agent's skills directory. The canonical skill identifier in [`SKILL.md`](SKILL.md) is `rune-migration`.

### Using the Skills CLI (Claude Code, Codex, and compatible agents)

```sh
# Install globally
npx skills add Adolanium/rune-migration-skill -g

# Or install into the current repository only
npx skills add Adolanium/rune-migration-skill
```

### Hermes Agent

```sh
# Install directly via git clone into ~/.hermes/skills/rune-migration
git clone https://github.com/Adolanium/rune-migration-skill.git ~/.hermes/skills/rune-migration
```

Then invoke in a Hermes session with `/skill rune-migration` (or preload via `hermes -s rune-migration`).

### Claude Code (Manual)

```sh
# Global (all projects)
git clone https://github.com/Adolanium/rune-migration-skill.git ~/.claude/skills/rune-migration

# Project-scoped (committed or local to one repository)
git clone https://github.com/Adolanium/rune-migration-skill.git .claude/skills/rune-migration
```

### Universal / Codex (`.agents/skills`)

```sh
# Global
git clone https://github.com/Adolanium/rune-migration-skill.git ~/.agents/skills/rune-migration

# Project-scoped
git clone https://github.com/Adolanium/rune-migration-skill.git .agents/skills/rune-migration
```

---

## Usage

Open the target application repository in your coding agent and invoke **Rune Migration** with clear scope and preservation constraints.

### Recommended Prompt

```text
Use Rune Migration to migrate this application
into a native Rune-powered Rust application.

Preserve all existing business logic, integrations,
data models and user-facing functionality.

First inspect the entire codebase and produce a migration plan.
Then implement incrementally and verify functional parity.
```

### Additional Focused Prompts

**Planning-only pass (before any code changes):**
```text
Use Rune Migration to run Phases A, B, and C on this repository.
Produce architecture-inventory.md and migration-plan.md pinned to the
latest dev rev of https://github.com/anomalyco/rune, and stop for review
before writing implementation code.
```

**Parity audit on an in-progress migration:**
```text
Use Rune Migration Phase F to audit our Rune migration branch against
main. Run headless --snap, --tree, --script, and --trace checks, verify
AccessKit accessibility and idle settle behavior, and fill out
parity-checklist.md with concrete evidence.
```

---

## Conceptual Migration Scenarios

The scenarios below illustrate how the methodology adapts across different architectures (these are conceptual patterns, not claims of completed third-party migrations):

1. **Electron + React Workbench with a Remote Node.js API**
   - *Preserve:* Remote Node.js/Express + PostgreSQL + WebSocket backend and local SQLite schema.
   - *Adapt:* Zustand stores and REST/WS clients move to Rune state `S`, `rune::machine`, `rune::Latest<T>`, and a background Tokio worker updating the UI via `AppHandle::update_if`.
   - *Replace:* Electron `BrowserWindow`, tray/menu boilerplate, React JSX, and CSS become native Rune `App`, `Chrome`, `App::tray`, `App::menu`, and an app-specific `rune_kit::Kit`.
   - See the full documentation-level dry-run walkthrough in [`tests/fixtures/sample-migration-scenario.md`](tests/fixtures/sample-migration-scenario.md).

2. **Tauri Desktop App (Rust Backend + React/Vue WebView)**
   - *Preserve:* Existing Rust business logic, database layer, and command handlers directly as an in-process domain crate.
   - *Adapt:* Replace WebView IPC serialization with typed Rust channel calls and `AppHandle::update_if`; keep existing app data directories readable.
   - *Replace:* Remove WebView frontend bundle only after native Rune views pass full parity checks.

3. **Existing Rust App (`egui` / `iced`) Moving to Rune**
   - *Preserve:* Pure Rust core crates, parsers, storage engines, and async background services verbatim.
   - *Adapt:* Extract any UI-coupled logic into `app-domain`; wire state updates into `AppSpec<S>` + `App::on_ready`.
   - *Replace:* Swap the presentation crate for retained keyed `El` trees, Taffy layout, analytic `Spring` transitions, and built-in AccessKit + headless verification.

---

## Feature Preservation & Safety Principles

Every migration run enforces 12 non-negotiable guardrails documented in [`SKILL.md`](SKILL.md):

- Never silently remove existing functionality or drop edge-case UI states.
- Never replace a functioning backend without a concrete, documented reason.
- Never invent Rune APIs—verify signatures and `[patch.crates-io]` pins against `anomalyco/rune`.
- Never claim feature parity without recorded evidence.
- Never delete original code prematurely or alter database schemas without a documented migration strategy.
- Preserve existing authentication, authorization, validation, secret handling, and user data compatibility.
- Keep the build green across checkpoints and document unsupported or **Target** Rune capabilities transparently.

---

## Verification Methodology

Rune includes deterministic headless verification directly in debug builds (and opt-in via `features = ["tooling"]` in release builds), requiring no display server. Rune Migration uses four verification layers detailed in [`references/verification.md`](references/verification.md):

1. **Build & Pin Hygiene:** `rune check` (or Rune's `scripts/check_rune_pins.py`), `cargo check --all-targets`, `cargo clippy`, and frame-loop I/O audit.
2. **In-Process Headless Rust Tests:** `App::headless_runtime(size, env)` and `Runtime::new` driving pointer/keyboard events and asserting `Runtime::accessibility_json()` / `Runtime::accessibility_action()`.
3. **Headless CLI Captures & Traces:**
   - `--snap` — deterministic PNG renders across named scenes (`--scene`), themes (`--theme dark|light`), viewports (`--size`), and macOS `--chrome` overlap checks.
   - `--tree` — element rects, styles, duplicate-key `warnings`, and full AccessKit `accessibility` tree JSON.
   - `--script` — timestamped JSON input playback (`tap`, `type`, `key`, `drag`, `scroll`, `paste`, `ime`, `file-dialog`, `close_request`) with `--strip` contact sheets and `--video` captures.
   - `--trace` — per-frame motion-lint JSONL proving spring continuity and zero CPU/GPU churn at rest (`animating: false`).
4. **Live End-to-End Parity Audit:** Side-by-side comparison against the original app for API payloads, persistence across restarts, auth/security controls, keyboard UX, and target OS behavior—recorded in [`templates/parity-checklist.md`](templates/parity-checklist.md).

---

## Repository Structure

```text
rune-migration-skill/
├── SKILL.md                                  # Primary Agent Skills entrypoint (frontmatter + 6-phase protocol)
├── README.md                                 # Project documentation and usage guide
├── LICENSE                                   # MIT License
├── CONTRIBUTING.md                           # Contribution and Rune-sync guidelines
├── .gitignore
├── references/
│   ├── rune-architecture.md                  # Verified anomalyco/rune architecture, pinning & built vs. Target matrix
│   ├── migration-mapping.md                  # Architectural mapping from React, Electron, TS/JS, Rust UI, Vue, Svelte, Tauri
│   ├── migration-workflow.md                 # Deep execution playbook for Phases A–E and large repositories
│   └── verification.md                       # Headless testing, CLI tooling (--snap/--tree/--script/--trace) & parity gates
├── templates/
│   ├── architecture-inventory.md             # Phase A–B reconnaissance & PRESERVE/ADAPT/REPLACE deliverable
│   ├── migration-plan.md                     # Phase C Rune design, pin record, checkpoints & risk register
│   └── parity-checklist.md                   # Phase F evidence-backed parity & limitations report
└── tests/
    ├── validate-skill.sh                     # Automated structure, metadata, link, and hygiene validator
    └── fixtures/
        └── sample-migration-scenario.md      # Documentation-level dry-run walkthrough (simulated scenario)
```

---

## Validation

Run the bundled validation suite locally (macOS, Linux, or Windows Git Bash):

```sh
bash tests/validate-skill.sh
```

It validates required files, Agent Skills `SKILL.md` frontmatter rules, progressive-disclosure wiring, relative Markdown links, anti-coupling hygiene, secret/path leakage checks, and dry-run fixture completeness.

---

## Contributing

Contributions that improve migration clarity, keep [`references/rune-architecture.md`](references/rune-architecture.md) and [`references/verification.md`](references/verification.md) aligned with upstream [`anomalyco/rune`](https://github.com/anomalyco/rune), or strengthen validation checks are welcome. See [`CONTRIBUTING.md`](CONTRIBUTING.md) before opening a pull request.

---

## License

MIT — see [`LICENSE`](LICENSE).
