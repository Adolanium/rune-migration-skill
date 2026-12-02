---
name: rune-migration
description: Migrate existing desktop, web, or Rust applications into native Rust applications powered by Anomaly's Rune UI framework while preserving business logic, data models, backends, integrations, and security controls. Use when migrating React, Electron, TypeScript/JavaScript, Vue, Svelte, Tauri, or other Rust UI codebases to Rune, planning a Rune migration, or verifying Rune UI feature parity.
license: MIT
compatibility: Requires a Rust toolchain (2024 edition) and access to https://github.com/anomalyco/rune at a pinned dev revision. Target OS build prerequisites vary by platform.
metadata:
  author: Adolanium
  version: "1.0.0"
  target_framework: "https://github.com/anomalyco/rune"
---

# Rune Migration

Migrate an existing application into a native Rust application powered by Anomaly's **Rune** UI framework (`https://github.com/anomalyco/rune`).

**Core principle: Preserve the application. Replace the presentation technology.**

An existing application carries accumulated business rules, integrations, security controls, and user expectations. Keep working backends, domain logic, data models, databases, and external integrations intact; replace only the presentation layer and adapt the boundary between UI and application logic.

## Authoritative Technical Source

Treat `https://github.com/anomalyco/rune` as the sole technical authority for Rune APIs, crate boundaries, CLI tooling, and platform capabilities.

Because Rune is pre-release and evolves rapidly, inspect the exact pinned `anomalyco/rune` revision you are targeting before writing Rust code:

1. Check Rune's root `Cargo.toml` for the current `[patch.crates-io]` list and `rust-toolchain.toml` for the expected toolchain.
2. Check `ARCHITECTURE.md` (what is built today) vs. `PLAN.md` (items marked **Target** that are not built yet).
3. Check `crates/rune/README.md`, `crates/rune-kit/README.md`, `crates/rune-cli/README.md`, and relevant platform docs (`WEB.md`, `ANDROID.md`, `IOS.md`).
4. Verify API signatures directly against the target Rune source rather than relying on memory or assumptions.

Never use single-application forks or OpenCode-specific architecture as a generic template. Build for the target application's own domain and visual identity.

## Reference Map (Progressive Disclosure)

Load supporting files only when entering the phase that requires them:

| When you need... | Read |
|---|---|
| Detailed execution playbook for Phases A–E (large repos, seam extraction, checkpoints) | [`references/migration-workflow.md`](references/migration-workflow.md) |
| Verified Rune architecture, crate stack, `[patch.crates-io]` pinning, built vs. Target matrix | [`references/rune-architecture.md`](references/rune-architecture.md) |
| Architectural mapping from React, Electron, TS/JS, Rust UI, Vue, Svelte, or Tauri to Rune | [`references/migration-mapping.md`](references/migration-mapping.md) |
| Headless verification (`--snap`, `--tree`, `--script`, `--trace`), `App::headless_runtime`, parity gates | [`references/verification.md`](references/verification.md) |
| Phase A–B output format | [`templates/architecture-inventory.md`](templates/architecture-inventory.md) |
| Phase C output format | [`templates/migration-plan.md`](templates/migration-plan.md) |
| Phase F output format | [`templates/parity-checklist.md`](templates/parity-checklist.md) |

## Migration Workflow

Execute phases in order. Do not begin writing UI code until Phases A–C are complete.

### Phase A: Codebase Reconnaissance

Inspect the entire target repository before proposing architectural changes. Read [`references/migration-workflow.md`](references/migration-workflow.md) when handling multi-package or large codebases.

Identify and record:
- Languages, frontend frameworks, backend services, and build/test tooling.
- Entry points, state management, routing, API clients, WebSocket/IPC channels, and background workers.
- Database schemas, local storage, configuration, authentication/authorization, and security controls.
- External integrations, platform hooks (tray, menus, shortcuts, file dialogs, deep links), and core user workflows.
- Dependencies coupling UI components to business logic.

Capture visual and behavioral baselines of the running original application (screenshots, accessibility/DOM snapshots, existing tests, or docs) where available.

**Completion criterion:** Populate [`templates/architecture-inventory.md`](templates/architecture-inventory.md) with every entry point, backend boundary, state store, data model, security control, and UI-to-logic dependency accounted for.

### Phase B: Logic Preservation Classification

Classify every inventoried module and capability into one of three buckets:

- **PRESERVE** — Business logic, domain services, data models, API clients, database schemas/operations, authentication/authorization logic, background workers, validation rules, and functioning backend servers (e.g., keep a working Node.js/Python/Go/Rust backend running as-is).
- **ADAPT** — State management bridges, client routing, event/IPC handling, app lifecycle, filesystem/persistence adapters, credential storage, and OS integrations.
- **REPLACE** — DOM rendering, framework-specific UI components, CSS presentation layers, browser-only UI plumbing, and obsolete desktop shells (such as Chromium renderer shells).

Document concrete rationale for every non-trivial boundary decision. Prefer preserving and wrapping existing logic over rewriting it in Rust.

**Completion criterion:** Every module in the architecture inventory has a **PRESERVE / ADAPT / REPLACE** classification, an explicit integration boundary, and written justification for any backend or logic rewrite.

### Phase C: Rune Architecture Design

Read [`references/rune-architecture.md`](references/rune-architecture.md) and [`references/migration-mapping.md`](references/migration-mapping.md), then inspect the target `anomalyco/rune` revision directly.

Design a Rune architecture tailored to the actual application:
- Workspace and crate layout (keep original code untouched alongside the new Rune crate/workspace until parity is proven).
- Rune dependency pin (`rev`) and exact `[patch.crates-io]` mirror in the workspace root `Cargo.toml`.
- Entry points (`AppSpec<S>`, `App<S>`, multi-window `WindowSpec`/`SharedWindowSpec<S>`, or `OverlaySpec`), application state `S`, explicit `rune::machine` state machines for modal/async flows, and pure view functions `fn(&S, &mut Cx<S>) -> El`.
- Component strategy (`rune-kit` generic components with app-specific `Kit` tokens vs. custom `El` builders) and theme extraction preserving the original visual identity.
- Navigation model, keyboard routing, and accessibility roles/labels.
- Off-UI-thread backend communication (`rune::Latest<T>`, `rune::task::spawn`/`serve`, `AppHandle<S>::update_if`, or channel + `Waker` drained in `poll`). Never perform blocking network or file I/O on the UI thread.
- Persistence and secret storage (`rune::prefs::Prefs`, `rune::dirs::AppDirs`, `rune::credentials::Credentials` off-thread) preserving compatibility with existing user data.
- Risk register identifying every potentially destructive change and unsupported/Target Rune capability.

**Completion criterion:** Produce [`templates/migration-plan.md`](templates/migration-plan.md) with every Rune API verified against the pinned revision, explicit migration risks documented, and an incremental checkpoint schedule ready to execute.

### Phase D: Incremental Implementation

Migrate in small, buildable, verifiable vertical increments. Keep the original application intact and recoverable throughout.

Follow this checkpoint sequence (adjusting order only when application dependencies require it):

1. **Compiling Rune shell** — Pin `rune` and `[patch.crates-io]`, verify `cargo check` / `rune check` with zero unused-patch warnings, and run a baseline `--snap` and `--tree`.
2. **Global theme and design tokens** — Implement the application's own colors, typography, spacing, radii, and light/dark/reduced-motion tokens (without imposing an unrelated brand theme).
3. **App shell and navigation** — Build top-level layout, routing state, window chrome/menus/shortcuts, and responsive sizing.
4. **First complete vertical slice** — Migrate one end-to-end feature including real state, validation, error/loading/empty states, and live or stubbed backend integration.
5. **Verify the slice** — Run headless tests, `--snap`, `--tree`, and scripted interaction before expanding scope.
6. **Remaining functional areas** — Migrate feature by feature, maintaining a green build and passing tests at every checkpoint.
7. **Full backend and persistence integration** — Connect all existing services, auth flows, background streams, and data stores; verify zero frame-loop I/O and zero idle redraw churn.
8. **Safe legacy cleanup** — Remove obsolete frontend code only after Phase F parity verification passes and cleanup is explicitly in scope.

**Completion criterion:** Every checkpoint compiles cleanly, passes tests, preserves original code recoverability, and leaves no half-wired placeholder screens.

### Phase E: UI Reconstruction

Recreate both visual fidelity and interactive behavior from the baseline inventory:

- Inventory and reconstruct every screen, dialog, popover, context menu, form, loading state, empty state, error state, responsive layout, theme variant, keyboard shortcut, and assistive-tech interaction.
- Assign stable explicit `.key(..)` identifiers to interactive controls, list items, modals, and animated elements.
- Provide explicit accessibility metadata (`El::role`, `El::label` on icon-only controls and editors, checked/expanded/selected states, `El::on_a11y_action` for composite widgets).
- Use Rune's native strengths: Taffy flex/grid layout, analytic springs (`Spring`) instead of view-rerun animation timers, `Live<T>` + `Tx::live_only()` for high-frequency motion, `El::virtual_rows` for large collections, and `TextEdit` for native text/IME editing.
- Preserve the application's established visual identity unless a redesign is explicitly requested.

**Completion criterion:** Every inventoried UI surface renders and behaves across idle, active, loading, empty, error, keyboard-focused, and reduced-motion states with explicit keys and accessible names.

### Phase F: Verification and Parity

Read [`references/verification.md`](references/verification.md) before executing verification.

A feature is complete only when its behavior, data flow, edge cases, and accessibility match the baseline with recorded evidence—never merely because a screen exists.

Run all applicable verification layers:
- **Build & pin hygiene:** `rune check` (or `scripts/check_rune_pins.py`), `cargo check`, `cargo clippy`.
- **Headless unit/integration tests:** `App::headless_runtime` / `Runtime::new` testing state transitions, keyboard/pointer flows, and `Runtime::accessibility_json` / `Runtime::accessibility_action`.
- **Headless CLI verification:** `--list-scenes`, `--snap` (visual stills), `--tree` (layout rects, styles, duplicate-key warnings, AccessKit tree), `--script` (end-to-end scripted input + `--strip` / `--video`), and `--trace` (motion continuity and zero-work-at-rest verification).
- **Functional & integration parity:** Verify live workflows, API requests/responses, authentication, error handling, persistence compatibility, performance, and platform behavior against the original application.

**Completion criterion:** Complete [`templates/parity-checklist.md`](templates/parity-checklist.md) with concrete evidence for every item and an honest list of any remaining limitations or unverified areas.

## Non-Negotiable Migration Safety Rules

1. **Preserve functionality** — Never silently drop existing features, workflows, or edge-case behaviors.
2. **Preserve functioning backends** — Never replace a working backend service without a concrete, documented architectural justification.
3. **Verify every Rune API** — Never invent Rune types, methods, crate features, or CLI flags; check the pinned `anomalyco/rune` source.
4. **Prove parity with evidence** — Never claim feature parity without test output, headless captures (`--snap`/`--tree`/`--script`/`--trace`), or verified manual checks.
5. **Protect original code** — Never delete original frontend or shell code until parity is verified and removal is safe and requested.
6. **Protect database schemas** — Never modify database schemas or on-disk formats without an explicit, documented migration strategy.
7. **Preserve security controls** — Maintain all existing authentication, authorization, input validation, secret handling, TLS, and sandboxing guarantees.
8. **Minimize dependencies** — Add Rust crates only when justified; avoid unnecessary runtime or build bloat.
9. **Keep builds green** — Maintain a compiling, testable application at every migration checkpoint.
10. **Document limitations honestly** — Record unsupported Rune features, platform differences, and deferred parity items transparently.
11. **Stay strictly in scope** — Avoid refactoring unrelated modules, APIs, or backend code outside the migration boundary.
12. **Preserve user data compatibility** — Keep existing config, preferences, credentials, and user data readable or provide a safe, reversible migration adapter.

## Handling Unsupported or Planned Rune Capabilities

When an application relies on a capability that is marked **Target** or unsupported on a required platform in the pinned Rune revision (for example, iOS `UITextInput`/VoiceOver, `Credentials::system` on web/Android, native file dialogs on web, or multi-megabyte single-field rope editing):

1. Flag the gap explicitly in the migration plan's risk register before implementation.
2. Check whether Rune provides an idiomatic alternative (e.g., handle-based `Tx::pick_file` on Android, `App::font_url` on web, virtualized multi-block editing instead of a single massive `TextEdit`).
3. If no native equivalent exists yet, implement a documented, safe fallback or keep the platform out of scope for the current milestone—never silently omit the feature or mark it complete.
