# Rune Migration Plan

> Produce this document during **Phase C (Rune Architecture Design)** after completing the Architecture Inventory and inspecting the target `anomalyco/rune` revision. Do not begin implementation until risks and checkpoints are documented.

## 1. Target Rune Revision & Verification Record

| Field | Value |
|---|---|
| **Rune Repository** | `https://github.com/anomalyco/rune` |
| **Pinned `dev` Revision (SHA)** | _Exact 40-char git commit SHA_ |
| **Rust Toolchain (`rust-toolchain.toml`)** | _e.g. Rust 2024 / toolchain version inspected_ |
| **Mirrored `[patch.crates-io]` Crates** | _List verified from pinned Rune `Cargo.toml`_ |
| **`rune` Features Enabled** | _e.g. default + `native-file-dialog` (desktop only); `tooling` in CI_ |
| **`rune-kit` Used? / Features** | _Yes/No; e.g. `syntax`, `markdown`, `mermaid`_ |
| **Companion Crates** | _e.g. `rune-notify`, `rune-i18n`, or none_ |
| **Target Platforms in Scope** | _macOS / Windows / Linux / Web / Android / iOS_ |

### Upstream Docs Verified at Pinned Rev
- [ ] `Cargo.toml` (`[patch.crates-io]` list matched verbatim)
- [ ] `ARCHITECTURE.md` (single-thread frame model & host capabilities confirmed)
- [ ] `PLAN.md` (checked **Target** items against app requirements)
- [ ] `crates/rune/README.md` and `crates/rune-kit/README.md` (APIs confirmed against source)
- [ ] Platform guides inspected for all in-scope targets (`WEB.md`, `ANDROID.md`, `IOS.md`)

---

## 2. Target Workspace & Module Architecture

```text
<repository>/
├── <existing-app>/          # Preserved intact until Phase F parity verification
└── <rune-workspace>/        # New native Rune client workspace (or crate in existing Cargo workspace)
    ├── Cargo.toml           # Workspace root with Rune pin + [patch.crates-io]
    ├── rune.toml            # Optional rune dev config
    └── crates/
        ├── app-domain/      # Pure Rust domain models, validation, state machines (zero Rune deps)
        ├── app-transport/   # Preserved backend API/WS/IPC clients, persistence, credentials
        └── app-ui/          # AppSpec<S>, theme/Kit, views, components, scenes, headless tests
```

Explain any adjustments to this layout for the repository's actual size and structure:
- _Rationale for chosen workspace layout._

---

## 3. Core Architecture Decisions

### Entry Points & Window Topology
- **Primary entry:** _`rune::run` / `App::new(spec)` / `rune::run_windows`_
- **Multi-window / overlays / tray:** _`WindowSpec`, `SharedWindowSpec<S>`, `OverlaySpec`, `App::tray`, `App::menu`, `App::shortcuts`_
- **Window chrome & lifecycle:** _`Chrome`, `App::on_ready`, `App::on_close_request`, `App::on_quit_request`, `App::on_open_url`, `App::single_instance`_

### State, Navigation, and Explicit State Machines
- **Root state `S`:** _Key fields owned by `Runtime<S>` (domain view-model, route, active overlays, widget states)_
- **Navigation model:** _`enum Route`, history stack, modal/dialog stack, deep-link mapping_
- **State machines (`rune::machine`):** _List timed/modal/async flows using `Attempt`/`Seq`/`Effects`_
- **High-frequency / large-data strategy:** _`Live<T>` + `Tx::live_only()`, `El::virtual_rows`, `rune::memo`, `Table`/`Tree`_

### Theme & Visual Identity Preservation
- **Palette & token mapping:** _How original colors, typography, radii, shadows, and light/dark/high-contrast modes map into `Kit` / `Theme`_
- **Fonts & icons:** _Bundled static font bytes (`AppSpec::fonts`), `AppSpec::families`, icon assets_
- **Component strategy:** _Which controls come from `rune-kit` vs. custom `El` builders_

### Backend, Persistence, and Security Integration
- **Preserved backend communication:** _HTTP/WS/gRPC/local sidecar protocol; background worker architecture (`rune::Latest`, `rune::task::spawn`/`serve`, or Tokio thread + `AppHandle::update_if`)_
- **Persistence & user data compatibility:** _`AppDirs` / `Prefs` / SQLite path mapping and legacy data compatibility_
- **Authentication & secrets:** _OAuth/session handling, off-thread `Credentials::system`, fallback behavior on unsupported targets, security invariants preserved_

---

## 4. Incremental Migration Checkpoints (Phase D)

| Checkpoint | Scope | Entry Criteria | Verification Gate |
|---|---|---|---|
| **1. Compiling Rune shell** | Workspace, pinned Rune + patches, minimal window + smoke scene | Plan approved | `rune check`, `cargo check`, baseline `--snap` + `--tree` |
| **2. Theme & design tokens** | Extracted light/dark palette, typography, metrics, token gallery scene | CP1 green | `--snap` visual check (light + dark), zero duplicate keys |
| **3. App shell & navigation** | Top-level layout, routing, menus, shortcuts, responsive bounds | CP2 green | `--script` route nav + `--tree` a11y landmarks |
| **4. First vertical slice** | _Name end-to-end feature slice + all UI states + transport_ | CP3 green | `App::headless_runtime` tests + `--snap`/`--tree`/`--script` |
| **5. Slice verification** | Audit first slice against baseline before scaling | CP4 green | Slice parity rows signed off |
| **6. Remaining features** | _List remaining feature slices in dependency order_ | CP5 green | Per-slice tests, `--snap`, `--tree`, `--script`, `--trace` |
| **7. Full backend & lifecycle** | Live services, auth, credentials, persistence, close/quit guards | CP6 green | Live E2E workflows, idle trace (`animating: false`), startup audit |
| **8. Legacy cleanup (optional)** | Retire obsolete frontend/shell only if in scope | Phase F complete | Full `parity-checklist.md` passed + rollback tag created |

---

## 5. Risk Register & Unsupported / Target Rune Capabilities

| Risk / Gap | Severity | Affected Feature / Platform | Mitigation / Fallback Strategy | Destructive? |
|---|---|---|---|---|
| _e.g. Legacy `userData` path differs from `AppDirs`_ | _High_ | _Existing user settings & offline DB_ | _Read legacy path or run non-destructive copy-on-first-launch with backup_ | _No_ |
| _e.g. Rune **Target** gap (iOS `UITextInput` / rope editor / etc.)_ | _Medium_ | _Specific platform or feature_ | _Document scope boundary or use verified alternative_ | _No_ |

### Rollback & Recovery Strategy
- Keep original application runnable on the main directory/branch until Phase F sign-off.
- Commit each checkpoint cleanly so any regression can be reverted independently.
- Tag the pre-cleanup commit before removing any legacy frontend files.

---

## 6. Verification Plan (Phase F Preview)

- **Headless scenes to register (`AppSpec::scenes`):** _List scenes (empty, loading, populated, error, dark/light, modal states)_
- **Scripted workflows (`--script`):** _List critical user journeys to automate_
- **Motion & idle traces (`--trace`):** _List animated transitions and idle-rest verification targets_
- **Live E2E & platform checks:** _Real backend, auth, persistence, and OS checklist_
