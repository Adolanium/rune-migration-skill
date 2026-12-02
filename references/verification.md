# Verification and Parity Guide (Phase F)

Verification is mandatory. A migrated feature is **not** complete merely because its screen compiles or renders—it is complete only when behavior, data flow, edge cases, accessibility, performance, and visual consistency are proven with recorded evidence.

All CLI flags, script formats, and runtime APIs below are verified against `https://github.com/anomalyco/rune` (reference snapshot rev `308baad4`). Always confirm flag support against your pinned revision via `<your-app> --help` (debug build).

---

## 1. Four-Layer Verification Strategy

Execute verification across all four layers and record results in [`../templates/parity-checklist.md`](../templates/parity-checklist.md):

1. **Build & Pin Hygiene** — Dependency pins, `[patch.crates-io]` integrity, clippy, and frame-loop hygiene.
2. **Deterministic Rust Headless Tests (`cargo test`)** — Fast in-process testing of state transitions, layout, input, and AccessKit accessibility via `App::headless_runtime` / `Runtime::new`.
3. **Headless CLI Captures & Motion Traces** — Visual PNG snapshots (`--snap`), structural + accessibility JSON dumps (`--tree`), scripted interaction replays (`--script`, `--strip`, `--video`), and motion/idle traces (`--trace`).
4. **Live End-to-End Parity Audit** — Running the real native application against real/staging backends, verifying auth, persistence, OS integrations, performance, and side-by-side comparison with the original application.

---

## 2. Layer 1: Build, Pin, and Frame-Loop Hygiene

Run before every checkpoint and before final verification:

```sh
# 1. Verify Rune git URL, rev, and [patch.crates-io] alignment
rune check
# Or, using Rune's upstream verification script:
# python3 path/to/rune/scripts/check_rune_pins.py --rune-manifest rune-Cargo.toml

# 2. Verify clean build with zero unused-patch warnings
cargo check --all-targets
cargo clippy --all-targets

# 3. Run domain, transport, and headless UI tests
cargo test
```

Also inspect for Rune runtime hygiene:
- Zero `Patch ... was not used in the crate graph` warnings from Cargo.
- Zero blocking file I/O (`std::fs`) or synchronous network/keychain calls inside `view()`, `poll()`, or event handlers.
- `AppSpec::poll` and `AppHandle::update_if` return `true` **only** when visible UI state changed.
- Non-visual startup tasks launch from `App::on_ready` (after frame 1) and land initial state with `tx.instant()`.
- Duplicate-key `warnings` array in `--tree` output is empty.

---

## 3. Layer 2: Deterministic Rust Tests (`App::headless_runtime` / `Runtime`)

Rune allows headless, windowless UI and accessibility tests directly inside `cargo test` with deterministic timing:

```rust
use rune::{App, AppSpec, Env, Runtime};

#[test]
fn toggle_workflow_updates_state_and_a11y() {
    let env = Env { system_dark: true, scale: 2.0 };
    let mut rt: Runtime<State> = App::new(build_spec())
        .headless_runtime((800.0, 600.0), env);

    // Frame 0 builds initial tree and layout
    rt.frame(0.0);

    // Locate an interactive element by its explicit `.key(..)`
    let (x, y) = rt.find("save-button").expect("save-button should be laid out");
    rt.pointer_move(x, y);
    rt.pointer_down(x, y);
    rt.pointer_up(x, y);

    // Advance deterministic frames for spring settling / follow-up commits
    for _ in 0..30 {
        rt.frame(1.0 / 60.0);
    }

    assert!(rt.state.saved);

    // Inspect AccessKit accessibility tree or invoke assistive actions
    let a11y = rt.accessibility_json();
    assert!(!a11y.is_null());
}
```

Key verified `Runtime<S>` test helpers:
- `App::headless_runtime(size, env)` — initializes the app with `AppSpec::init`/`App::init`, `setup`, fonts, `poll`, `on_key`, and optional `playground`, without opening an OS window (note: `on_ready` is skipped in headless mode unless running CLI with `--realtime`).
- `Runtime::new(state, view, size, env)` — lightweight runtime directly from state + view function.
- `rt.frame(dt)` — steps one deterministic frame; returns whether the runtime still needs animation frames (`false` confirms settled/idle!).
- `rt.find(key)` / `rt.presented(key)` — returns center `(x, y)` or presented `([x, y, w, h], opacity)` of a keyed element.
- `rt.pointer_move(x, y)`, `rt.pointer_down(x, y)`, `rt.pointer_up(x, y)`, `rt.key(key_event)` — synthetic pointer and keyboard input.
- `rt.update(|s, tx| ..)` / `rt.update_if(|s, tx| ..)` — apply external state updates deterministically.
- `rt.elements()` — inspect every laid-out `ElementInfo`.
- `rt.accessibility_tree()`, `rt.accessibility_json()`, `rt.a11y_json()`, `rt.accessibility_action(key, action, data)` — inspect and drive AccessKit accessibility nodes directly.

### Isolating Persistence and Credentials in Tests

Never touch real user directories or OS keychains during automated tests or headless runs:
- Set `RUNE_DIRS_ROOT=<tempdir>` (redirects `AppDirs` and `Prefs` under `<tempdir>`) or `RUNE_PREFS_DIR=<tempdir>`, or inject `Prefs::memory()`.
- `Credentials::system()` automatically switches to a process-local in-memory store during headless runs (`--snap`/`--tree`/`--script`/`--html`), inside `App::headless_runtime`, or when `RUNE_CREDENTIALS=memory` is set. For raw `Runtime::new` tests, inject `Credentials::memory()` or set `RUNE_CREDENTIALS=memory`.

---

## 4. Layer 3: Headless CLI Tooling (`--snap`, `--tree`, `--script`, `--trace`)

Debug builds automatically include Rune's headless CLI flags on apps run via `rune::run`, `App::run`, or `rune::run_windows`. Release builds include them only when compiled with `rune` feature `tooling` (and `keys-overlay` for `--keys` / `--pointer`).

Headless CLI runs execute the real layout engine and renderer on a deterministic virtual clock and require **no display server** (no Xvfb/Wayland/window session needed).

### Naming Scenes for Testability

Register deterministic UI states in `AppSpec::scenes` so every screen and edge state can be snapped and audited repeatably:

```rust
AppSpec::<State> {
    scenes: &[
        ("empty", |s| s.load_empty_fixture()),
        ("loading", |s| s.set_loading()),
        ("populated", |s| s.load_sample_fixture()),
        ("error", |s| s.set_network_error()),
        ("modal-open", |s| s.open_delete_dialog()),
    ],
    ..AppSpec::new("My App", (1280.0, 800.0), State::default, view)
}
```

Use `rune::scene_hover("key")` and `rune::scene_focus("key", true)` inside scene functions when snapping hover/focus states, and `App::settle_ready` when a scene performs multi-pass layout settling before `--settle`.

### Verified Headless CLI Commands

#### Discover scenes and windows
```sh
cargo run -- --list-scenes
cargo run -- --list-windows
```

#### Visual snapshots (`--snap`)
```sh
# Render a specific scene in dark/light mode at 2x scale after settling
cargo run -- --scene populated --theme dark --size 1280x800 --scale 2 --settle --snap out/populated-dark.png
cargo run -- --scene populated --theme light --size 1280x800 --scale 2 --settle --snap out/populated-light.png

# Capture a specific virtual timestamp (seconds or script mark)
cargo run -- --scene loading --at 0.4 --snap out/loading-0.4s.png

# Crop to a specific keyed element or rect (repeatable for --strip)
cargo run -- --scene populated --crop sidebar --snap out/sidebar.png

# Check macOS traffic-light overlap on full-size-content windows
cargo run -- --scene populated --chrome --snap out/chrome-check.png

# Target a secondary window or overlay in multi-window apps
cargo run -- --window settings --snap out/settings.png
```

#### Structural & Accessibility Tree Inspection (`--tree`, `--tree-at`)
```sh
cargo run -- --scene populated --settle --tree out/tree.json
cargo run -- --script scripts/workflow.json --tree out/workflow-tree.json --tree-at 0.2,0.8,1.5
```

Inspect `out/tree.json` for:
- `warnings`: must be empty (catches duplicate element keys).
- `elements`: check `key`, `path`, `role`, `label`, `text`, `rect`, `target`, `opacity`, `fill`, `focusable`, `focused`, `focusVisible`, `inert`, `secure` (ensure secrets redact `caret`), `expanded`, `itemSelected`.
- `accessibility`: complete AccessKit tree dump—verify headings, landmarks, button/input names, checked/expanded/selected states, modal pruning, and zero unlabelled icon buttons.
- `animating`: confirm `false` when settled at rest.
- `popupMenu`, `fileDialog`, `tooltip`, `imeArea`, `preedit`: verify active overlay/IME geometry.

#### Scripted End-to-End Interaction (`--script`, `--strip`, `--video`, `--window-script`)

Write timestamped interaction scripts as JSON (`{"events": [...]}` or a bare array). Verified event forms from `crates/rune/src/tooling/script.rs`:

```json
{
  "events": [
    {"t": 0.10, "type": "tap", "key": "search-input", "hold": 0.04},
    {"t": 0.20, "type": "type", "text": "timeout", "every": 0.03},
    {"t": 0.50, "type": "key", "name": "Enter"},
    {"t": 0.65, "type": "mark", "name": "results-ready"},
    {"t": 0.70, "type": "tap", "key": "row-0", "wait_s": 1.0},
    {"t": 0.90, "type": "scroll", "key": "detail-scroll", "dy": -240, "dur": 0.25},
    {"t": 1.30, "type": "key", "name": "Escape"}
  ]
}
```

Supported verified script primitives include:
- **Pointer & gestures:** `move`, `down`, `up`, `tap`/`click`, `double-click`/`triple-click`, `secondary-click`, `drag` (`to` element key or `dx`/`dy` + `dur`), `scroll`, `fling`, `wheel`, `magnify`, `rotate`, `smart-magnify`, `pointer-motion`.
- **Keyboard, text, clipboard, IME:** `type`, `key` (`name`, `mods`, `code`, `repeat`), `key-up`, `paste` (`"paste": "text"` or `{"text", "html", "rtf", "png"}`), `ime` (`preedit`/`commit`/`select`), `physical`, `modifier`, `hold`, `shortcut`, `focus_key` (`ring`).
- **Window, menus, dialogs, OS events:** `window` (select window key), `focus` (window focus bool), `resize`, `menu`, `menu-pick` (`id`), `menu-cancel`, `file-dialog` (`path` or `paths`), `file-dialog-cancel`, `drag_files`, `drop_files`, `open_url`, `open_files`, `reopen`, `power`, `close_request`, `quit_request`, `mark` (`name`), and `wait_s` (wait for keyed element to appear).

Run scripts headlessly:
```sh
# Capture final state after scripted workflow
cargo run -- --script scripts/triage-flow.json --at mark:results-ready+0.2 --snap out/flow.png --tree out/flow.json

# Generate a contact-sheet filmstrip of sampled frames
cargo run -- --script scripts/triage-flow.json --frames 48 --every 4 --cols 6 --strip out/flow-strip.png

# Record video (requires ffmpeg on PATH) with keycap & click overlays
cargo run -- --script scripts/triage-flow.json --duration auto --video out/flow.mp4 --keys --pointer

# Replay the same script on the wall clock in a real native window
cargo run -- --window-script scripts/triage-flow.json
```

#### Motion Continuity and Idle-Cost Trace (`--trace`)
```sh
# Virtual-clock motion trace
cargo run -- --script scripts/triage-flow.json --frames 90 --trace out/flow.jsonl

# Native window submission trace (for real GPU present timing)
cargo run -- --native --trace out/native.jsonl
```

Inspect `out/flow.jsonl` (and optionally run Rune's `scripts/motion-audit` if you have a local Rune checkout):
- Confirm `quality.animating` returns to `false` (and `quality.why` empties) once interactions settle—proving zero idle CPU/GPU churn.
- Check `retarget` and `quality.velocity_error_pt_s` to verify smooth velocity-preserving spring transitions without unexpected teleports.
- Check `quality.cpu_ms` for frame spikes during scrolling, filtering, or large-list updates.
- Pass `--trace-all` when unkeyed elements also need tracking.

#### Web Static Export (`--html`, when targeting `wasm32`)
```sh
cargo run -- --html dist/index.html --html-widths 360,640,1024
```
Verify semantic tags, responsive `@media` widths, and fallback readability when targeting web.

---

## 5. Layer 4: End-to-End Parity Checklist Dimensions

Verify every dimension below against the original application before claiming parity:

| Dimension | What Must Be Proven |
|---|---|
| **1. Feature parity** | Every inventoried feature, secondary action, bulk operation, and edge case works identically. |
| **2. User workflows** | Complete end-to-end journeys (create → read → update → delete, search/filter/sort, export/import, undo/redo) succeed without dead ends. |
| **3. API behavior** | Identical request payloads, headers, auth tokens, pagination, retry/backoff, cancellation, and real-time stream updates against the preserved backend. |
| **4. Data persistence** | Settings, drafts, caches, and databases read existing user data cleanly and survive restart without corruption or schema drift. |
| **5. Authentication & security** | Sign-in, token refresh, logout, session expiry, RBAC enforcement, input validation, secret redaction (`secure` fields), and OS credential storage work without regressing security controls. |
| **6. Error handling** | Network offline, HTTP 4xx/5xx, timeouts, malformed responses, disk/permission failures, and validation errors surface clear, recoverable UI states. |
| **7. Navigation** | Route transitions, back/forward history, deep links (`on_open_url`), unsaved-changes close/quit guards (`on_close_request`/`on_quit_request`), and multi-window state sync work cleanly. |
| **8. Accessibility** | Every interactive control has a role and accessible name in `--tree` (`accessibility`), icon buttons have `.label(..)`, modals prune background content, and keyboard/screen-reader navigation succeeds. |
| **9. Keyboard behavior** | Tab order, focus rings, arrow navigation, `Escape` dismissal, `Return` submit, IME composition, clipboard copy/paste, and platform shortcuts (`Cmd` vs. `Ctrl`) match baseline expectations. |
| **10. Visual consistency** | Side-by-side comparison of `--snap` PNGs against original screenshots across light/dark themes, window sizes, empty/loading/error states, and Reduced Motion. |
| **11. Performance** | Responsive input, virtualized large lists, bounded caches, zero file I/O in frames, and zero frames/GPU work at rest (`animating: false`). If measuring wall-clock frame times, build with `--profile perf` or `--release` and note what headless runs omit (GPU upload/present). |
| **12. Platform compatibility** | Verified on every in-scope target OS (macOS, Windows, Linux, web, Android, iOS), with any unsupported platform features or Rune **Target** gaps explicitly documented. |

---

## 6. Evidence & Honesty Bar

- **Never mark an item `Pass` without concrete evidence** (test name + command, `--snap`/`--tree`/`--script`/`--trace` artifact path, or observed live verification step).
- **Separate tested vs. untested platforms:** If verified only on macOS headless and desktop, state that Windows/Linux/web were not runtime-verified yet.
- **Document limitations transparently:** Any unsupported Rune feature (e.g., iOS `UITextInput`, web `Credentials::system`) or deferred edge case belongs in the **Outstanding Limitations** section of `parity-checklist.md`.
