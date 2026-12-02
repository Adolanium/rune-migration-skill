# Feature Parity & Verification Checklist

> Maintain this checklist throughout **Phase D–F**. Never mark an item `Pass` without concrete recorded evidence (command, test name, `--snap`/`--tree`/`--script`/`--trace` artifact, or observed live verification).

## 1. Verification Run Metadata

| Field | Value |
|---|---|
| **Application Name** | _Application name_ |
| **Baseline Reference** | _Original app commit/version compared against_ |
| **Migrated Build Commit** | _Commit SHA verified_ |
| **Pinned Rune Revision** | _Exact `anomalyco/rune` commit SHA_ |
| **Tested Platforms & Environments** | _OS, architecture, GPU/headless backend, Rust toolchain_ |
| **Untested Platforms (explicit)** | _Any in-scope target OS not yet runtime-tested_ |

---

## 2. Build, Pin, and Runtime Hygiene Gates

| Gate | Status (`Pass` / `Fail` / `N/A`) | Command & Observed Evidence |
|---|---|---|
| Rune pin & `[patch.crates-io]` alignment (`rune check` / `check_rune_pins.py`) | _Status_ | _Command + exit status + zero unused-patch warnings_ |
| Clean build & lint (`cargo check --all-targets`, `cargo clippy --all-targets`) | _Status_ | _Command + summary_ |
| Automated Rust test suite (`cargo test`, including `App::headless_runtime`) | _Status_ | _Test count passed / failed_ |
| Zero duplicate-key warnings (`--tree` `warnings: []`) | _Status_ | _Inspected tree JSON paths_ |
| Zero frame-loop file/blocking I/O (`std::fs`, blocking HTTP/keychain off UI thread) | _Status_ | _Audit notes / code inspection_ |
| Zero idle CPU/GPU work at rest (`--trace` `animating: false` after settle) | _Status_ | _Trace path + settled frame check_ |

---

## 3. Feature & User Workflow Parity Matrix

Status values: `Pass` (verified with evidence) · `Partial` (works with documented gap) · `Gap` (not implemented or blocked) · `Deferred` (explicitly out of scope for current milestone).

| Feature / Workflow | Original Behavior | Migrated Status | Verification Evidence (Test / Script / Snap / Live Check) |
|---|---|---|---|
| _e.g. Sign-in & session refresh_ | _OAuth2 PKCE + OS keychain_ | _Status_ | _Evidence_ |
| _e.g. Primary list, search, filter, sort_ | _Debounced API search + virtual list_ | _Status_ | _Evidence_ |
| _e.g. Create / Edit / Delete flow_ | _Validation, optimistic state, error retry_ | _Status_ | _Evidence_ |
| _e.g. Settings & persistence_ | _Reads legacy prefs, survives restart_ | _Status_ | _Evidence_ |

---

## 4. UI States, Keyboard, and Accessibility Matrix

| Dimension | Checked Items | Status | Evidence |
|---|---|---|---|
| **All UI states** | Idle, loading, empty, populated, validation error, network error, offline | _Status_ | _Scene names + `--snap` / `--tree` paths_ |
| **Visual consistency** | Side-by-side comparison vs. original screenshots (light + dark + resize) | _Status_ | _Baseline vs. `--snap` artifact paths_ |
| **Window chrome & overlays** | macOS `--chrome` traffic-light overlap check, modals, popovers, context menus, toasts | _Status_ | _`--chrome` / `--snap` / `--tree` output_ |
| **Keyboard behavior** | `Tab`/`Shift+Tab`, arrow keys, `Escape`, `Return`, shortcuts, IME, clipboard copy/paste | _Status_ | _`--script` files + `cargo test` names_ |
| **Accessibility (AccessKit)** | Roles, labels on icon buttons & editors, checked/expanded/selected, modal pruning, `secure` redaction | _Status_ | _`--tree` `accessibility` dump + `Runtime::accessibility_action` tests_ |
| **Reduced Motion & contrast** | `Cx::reduced_motion()` fade fallback, high-contrast / system theme switching | _Status_ | _Test / `--snap` with contrast/reduced-motion env_ |

---

## 5. Backend, Data, Security, and Performance Parity

| Dimension | Verification Criteria | Status | Evidence |
|---|---|---|---|
| **API / Backend behavior** | Preserved backend endpoints, payloads, headers, retries, streaming/WebSockets | _Status_ | _Integration test / traffic check_ |
| **Data & schema preservation** | Existing DB schemas intact; legacy user config/data readable; restart persistence verified | _Status_ | _Test fixture / live upgrade check_ |
| **Security controls** | Authz checks, TLS, input validation, `secure` text redaction, off-thread `Credentials::system`, local sidecar auth (if used) | _Status_ | _Code audit + test cases_ |
| **Error handling** | Offline, HTTP 4xx/5xx, timeout, malformed payload, disk error recovery | _Status_ | _Fault-injection tests / scenes_ |
| **Performance** | Virtualized lists, bounded caches, startup `on_ready` + `tx.instant()`, settled `--trace` CPU/motion audit | _Status_ | _Trace path / `--profile perf` notes (state what headless excludes)_ |
| **Platform compatibility** | Behavior verified per in-scope OS (menus, tray, file dialogs, deep links, close/quit guards) | _Status_ | _Per-OS verification log_ |

---

## 6. Headless Artifacts Log

| Artifact Path | Command Run | What It Verifies |
|---|---|---|
| _e.g. `artifacts/main-dark.png`_ | _`cargo run -- --scene populated --theme dark --settle --snap ...`_ | _Visual layout & dark theme fidelity_ |
| _e.g. `artifacts/main-tree.json`_ | _`cargo run -- --scene populated --settle --tree ...`_ | _Zero key warnings & AccessKit roles/labels_ |
| _e.g. `artifacts/flow-strip.png`_ | _`cargo run -- --script scripts/flow.json --frames 48 --every 4 --strip ...`_ | _End-to-end interactive flow_ |
| _e.g. `artifacts/flow.jsonl`_ | _`cargo run -- --script scripts/flow.json --frames 90 --trace ...`_ | _Spring continuity & idle settle (`animating: false`)_ |

---

## 7. Outstanding Limitations & Known Gaps

List every unverified area, platform delta, or Rune **Target** limitation honestly before sign-off:

- _e.g. Windows and Linux live desktop verification pending CI/hardware run; verified headlessly on macOS._
- _e.g. Feature X depends on a Rune **Target** capability; documented fallback active._
