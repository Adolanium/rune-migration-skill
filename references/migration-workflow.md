# Migration Workflow Playbook (Phases A–E)

Operational guidance for executing Phases A through E cleanly across small tools and large multi-package repositories. For Phase F verification commands and parity gates, read [`verification.md`](verification.md).

---

## Phase A: Codebase Reconnaissance

Goal: Build a complete, verified picture of what the application actually does before making architectural decisions.

### 1. Systematic Survey (Including Large Repositories)

Do not read every file blindly. Survey top-down in four passes:

1. **Manifests & build graph:** Inspect root manifests (`package.json`, `pnpm-workspace.yaml`, `Cargo.toml`, `pyproject.toml`, `go.mod`, `electron-builder.*`, `tauri.conf.json`, `Dockerfile`, CI workflows). Map every package, binary, and script.
2. **Entry points & lifecycle:** Locate application boot (`main.ts`, `index.tsx`, `electron/main.ts`, `preload.ts`, `src-tauri/src/main.rs`, `src/main.rs`), CLI flags, environment variables, single-instance locks, deep links, auto-update, and graceful shutdown hooks.
3. **Data, API, and security boundaries:** Trace every API client, GraphQL schema, WebSocket/SSE stream, IPC channel (`ipcMain.handle`, `#[tauri::command]`), database schema/migration folder, local file store, auth/token flow, permission check, and secret store.
4. **UI surface & coupling map:** Enumerate routes/screens, modals/dialogs, menus, trays, keyboard shortcuts, design tokens/CSS themes, and identify where domain logic is cleanly separated vs. tangled inside UI components/hooks.

### 2. Capturing the Behavioral and Visual Baseline

Before writing Rune code, establish an objective baseline to compare against in Phase F:

- Run the original application (or its test/Storybook suite) where possible.
- Capture screenshots of key screens in light/dark themes and key states (idle, loading, empty, populated, validation error, modal open).
- Record existing automated tests (`npm test`, `playwright`, `vitest`, `cargo test`) and API contract fixtures.
- Inspect accessibility roles, tab order, and keyboard shortcuts in the live app or source code.

### 3. Output

Complete [`../templates/architecture-inventory.md`](../templates/architecture-inventory.md). Confirm there are no unexplained entry points, hidden IPC handlers, or undocumented persistence paths before advancing to Phase B.

---

## Phase B: Logic Preservation Classification

Goal: Draw an explicit, defensible boundary between what stays intact, what adapts, and what gets replaced.

### Decision Rules

Apply these rules to every module in the architecture inventory:

1. **Default to PRESERVE** for:
   - Remote servers, APIs, GraphQL/gRPC services, background job queues, and databases.
   - Existing pure business logic crates/modules (pricing, scheduling, sync engines, parsers, validators, authz evaluators).
   - Security controls (TLS verification, auth token validation, RBAC checks, rate limiting, input sanitization, secret redaction).
   - Configuration schemas and existing user data formats.
2. **Classify as ADAPT** when existing functionality must cross a new boundary:
   - Client state stores → Rune `S` + `rune::machine` + off-thread service bridge.
   - Client router → typed `enum Route` + history stack + `App::on_open_url`.
   - Electron `ipcRenderer` / Tauri invoke → local sidecar client or direct Rust service call.
   - Local storage / keychain / file dialogs / OS notifications → `rune::prefs`, `rune::dirs`, `rune::credentials`, `FileDialogs`, `rune-notify`.
3. **Classify as REPLACE** only for presentation and obsolete shell layers:
   - DOM/JSX/HTML/CSS component code and browser-specific polyfills.
   - Chromium/Electron window-shell boilerplate (`BrowserWindow` plumbing) once every preload/main capability has a documented owner.
   - Obsolete frontend bundlers (Webpack/Vite/Babel) *only if* no web build or preserved frontend target still requires them.

### Handling Tangled UI + Business Logic

When domain rules are embedded inside UI components (e.g., validation, optimistic updates, retry backoff, or formatting inside React components):
- Document each tangled rule explicitly in the inventory.
- Extract the rule into a testable, Rune-free Rust `domain` module (or into the preserved backend service) **before** wiring views to it.
- Write unit tests for the extracted domain rules matching the original behavior before moving on.

### Output

Complete the classification table and rationale sections in `architecture-inventory.md`. Any decision to rewrite a functioning backend or alter a database schema must include a concrete engineering justification and explicit user sign-off.

---

## Phase C: Rune Architecture Design

Goal: Produce a concrete, API-verified technical blueprint before editing application code.

### 1. Inspect the Pinned Rune Revision

Pin a concrete `anomalyco/rune` `dev` commit SHA and verify:
- Exact `[patch.crates-io]` list in Rune's `Cargo.toml`.
- Required Rust version in Rune's `rust-toolchain.toml`.
- Exact API signatures in `crates/rune/src/` and `crates/rune-kit/src/` for every type, builder, and feature planned.
- Platform support status in `ARCHITECTURE.md`, `PLAN.md`, `WEB.md`, `ANDROID.md`, and `IOS.md`.

### 2. Design a Clean Rust Workspace Layout

Prefer a layout that keeps the original application buildable and recoverable during migration—for example, a dedicated Rune directory/workspace alongside the existing app (or a new crate in an existing Cargo workspace):

```text
<repo>/
├── <existing-app>/          # Untouched until parity is verified
└── rune-client/             # (or crates/ui-rune/ in an existing Rust workspace)
    ├── Cargo.toml           # Workspace root carrying [patch.crates-io] for Rune
    ├── rune.toml            # Optional rune-cli dev config
    └── crates/
        ├── app-domain/      # Rune-free domain models, validation, pure state machines
        ├── app-transport/   # API/WS/IPC/sidecar clients, persistence & credential adapters
        └── app-ui/          # Rune AppSpec, theme/Kit, views, components, headless tests
```

Adjust structure to fit project scale: a small single-purpose tool may use one crate with clean modules (`domain.rs`, `transport.rs`, `theme.rs`, `ui/`, `main.rs`), while a large enterprise app benefits from multi-crate separation so `app-domain` and `app-transport` compile and test quickly without GPU dependencies.

### 3. Design Every Core Seam

Specify in [`../templates/migration-plan.md`](../templates/migration-plan.md):
- **Theme preservation:** Extract the original app's color tokens (light/dark/high-contrast), font families/weights (bundle static TTF/OTF bytes in `AppSpec::fonts` if custom fonts are required), type scale, spacing, radii, and elevation into a dedicated `theme` module (`Kit` / `Theme`).
- **State & machines:** Define root `State`, route enum, modal/overlay state, and `rune::machine` state machines for async/timed flows.
- **Backend bridge:** Define exact concurrency mechanism (`Latest<T>`, `task::spawn`/`serve`, or background Tokio thread + `AppHandle::update_if`) and error/offline/reconnect handling.
- **Persistence & user data compatibility:** Specify exact config/data/cache/credential paths and verify backwards compatibility with existing user data.
- **Risk register:** Explicitly list potentially destructive operations (data migration, auth token format changes, sidecar lifecycle, platform-specific gaps, Rune **Target** limitations) and mitigation/rollback plans.

---

## Phase D: Incremental Implementation

Goal: Deliver working, verified vertical slices while keeping the build green and original code intact at every step.

### The 8-Checkpoint Sequence

1. **Checkpoint 1 — Compiling Rune shell:**
   - Initialize the Rust/Rune crate(s) with pinned `rev` and `[patch.crates-io]`.
   - Verify `rune check` (or `cargo check`) with zero `Patch ... was not used` warnings.
   - Add a smoke scene and run `--snap` + `--tree` to confirm headless tooling works immediately.
2. **Checkpoint 2 — Global theme and design tokens:**
   - Implement the extracted palette, typography, radii, shadows, and `Kit` metrics (light + dark + reduced-motion compatibility).
   - Add a theme/component showcase scene (or `App::playground` stories) and visually inspect `--snap` outputs.
3. **Checkpoint 3 — Application shell and navigation:**
   - Implement window configuration (`AppSpec`, `Chrome`, menus, shortcuts, tray/overlays if used), top-level layout (`SplitView`/`Sidebar`/`Toolbar`/`TabStrip` or custom shell), and typed route switching.
   - Verify navigation with keyboard shortcuts, `--tree` accessibility roles, and `--script`.
4. **Checkpoint 4 — First complete vertical slice:**
   - Choose one high-value, representative workflow (e.g., login + list view + detail view + create/edit action) rather than stubbing all screens at once.
   - Wire real domain validation, loading/empty/error states, and backend/transport integration (plus deterministic test doubles for headless tests).
5. **Checkpoint 5 — Verify the first slice:**
   - Write `App::headless_runtime` unit tests, capture `--snap` / `--tree` / `--script` / `--trace`, and verify against the original app's behavior. Fix architectural issues here before scaling out.
6. **Checkpoint 6 — Migrate remaining functional areas:**
   - Repeat vertical slice → test → visual/tree inspection for each remaining feature domain.
   - Keep commits coherent and scoped per feature slice.
7. **Checkpoint 7 — Full backend, lifecycle, and data integration:**
   - Connect all live services, background streams, sidecars (if preserved), auth flows, OS credentials, file dialogs, deep links, close/quit guards (`App::on_close_request` / `on_quit_request`), and persistence.
   - Audit startup (`App::on_ready`, `tx.instant()`), frame-loop hygiene (zero `std::fs`/blocking I/O), and idle behavior (zero redraws at rest).
8. **Checkpoint 8 — Safe legacy cleanup (only when explicitly safe and requested):**
   - Complete Phase F verification first.
   - Remove obsolete frontend/shell code only after parity evidence is recorded, rollback via Git history/tag is assured, and no remaining workflow or deployment target still depends on the legacy frontend.

---

## Phase E: UI Reconstruction

Goal: Reconstruct the full interactive surface and visual identity of the original application using native Rune ergonomics.

### UI Surface Checklist

For every screen and workflow in the inventory, explicitly reconstruct and verify:

- **Layout & responsiveness:** Primary layout, resizable splits, minimum window size (`AppSpec::min_size`), overflow scrolling (`.min_h(0.0)` in flex columns), sticky headers, and text truncation (`.truncate()` / `.shrink()`).
- **Interactive controls & forms:** Buttons, icon buttons (with `.label(..)`), toggles, checkboxes, radios, selects/comboboxes, sliders, date/time pickers, `TextEdit` inputs/textareas, validation messages, submit-on-Enter, and disabled states.
- **Overlays & dialogs:** Modals (`Dialog`, focus trapping, `Escape` dismissal, unsaved-changes confirmation), popovers, tooltips, dropdown/context menus (`rune_kit::root(body, layer)` + `.anchored*`), and toast notifications.
- **All UI states:** Idle, hover, pressed, keyboard-focused (`focusVisible`), disabled, loading/skeleton, empty state (with primary CTA), partial/paginated state, offline/reconnecting, and actionable error states.
- **Themes & user preferences:** Light mode, dark mode, system theme switching (`Cx::system_dark()`, `ColorScheme`), high-contrast / increased-contrast tokens, text scaling, and Reduce Motion (`Cx::reduced_motion()`).
- **Keyboard & accessibility:** Complete `Tab` / `Shift+Tab` order, arrow-key navigation in lists/menus/trees/tables, app shortcuts matching original bindings (platform-aware `Cmd` vs. `Ctrl`), AccessKit roles, accessible names, live regions for alerts/toasts, and `secure` masking on password fields.
- **Visual identity fidelity:** Match the original app's palette, typographic hierarchy, density, iconography, and motion character unless a redesign was explicitly requested.
