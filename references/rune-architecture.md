# Rune Architecture Reference

Technical reference for Anomaly's **Rune** UI framework (`https://github.com/anomalyco/rune`), verified against the upstream repository (reference snapshot: `dev` rev `308baad4`, 2026-12-02, Rust 2024 / toolchain `1.99.1`).

> **Version Verification Mandate:** Rune is pre-release and evolves rapidly. Always inspect the exact `anomalyco/rune` commit you pin before relying on any API signature, crate feature, `[patch.crates-io]` entry, or platform capability listed below.

---

## 1. Pre-Implementation Inspection Checklist

Before designing or writing code against a pinned Rune revision (`<rev>`), inspect these upstream files:

1. `Cargo.toml` — workspace members, Rust edition, and the authoritative `[patch.crates-io]` block.
2. `rust-toolchain.toml` — pinned Rust compiler channel and target components.
3. `ARCHITECTURE.md` — current in-code architecture (frame flow, state ownership, hosts, renderer).
4. `PLAN.md` — long-term direction; items explicitly marked **Target** are not yet implemented.
5. `crates/rune/README.md` — core API guide, Cargo features, key routing, accessibility, startup rules, and headless tooling.
6. `crates/rune-kit/README.md` — generic brand-free component builders and `Kit` theming tokens.
7. `crates/rune-cli/README.md` — `rune new`, `rune dev`, `rune check`, `rune doctor`, and `rune.toml`.
8. Platform guides where relevant: `WEB.md`, `ANDROID.md`, `IOS.md`.
9. `examples/README.md` — runnable reference apps demonstrating idiomatic patterns (`hello`, `todo`, `fetch`, `settings`, `launcher`, `drop-files`, `rich-clipboard`, `web-hello`).

---

## 2. Dependency Pinning and Workspace Setup

### Pinning Rune and Mirroring `[patch.crates-io]`

Rune is consumed by pinning a `dev` git revision (`dev` is fast-forward-only and never rewritten). Because Cargo does **not** inherit `[patch.crates-io]` from dependencies, the consuming workspace root `Cargo.toml` must declare both the Rune dependency and every patched crate at the **exact same git URL and `rev`**:

```toml
[dependencies]
rune = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
# Optional brand-free component library:
rune-kit = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }

[patch.crates-io]
winit = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
sctk-adwaita = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
parley_engine = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
wgpu-hal = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
naga = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
accesskit_windows = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
accesskit_macos = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
accesskit_atspi_common = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
accesskit_unix = { git = "https://github.com/anomalyco/rune", rev = "<dev-rev>" }
```

Verify pin alignment after every setup or bump:
- Via CLI: `rune check` (or `rune check --pins-only`).
- Via script from Rune repo: `python3 scripts/check_rune_pins.py --rune-manifest rune-Cargo.toml`.
- Confirm `cargo check` emits zero `Patch ... was not used in the crate graph` warnings.
- Pair `winit` with `sctk-adwaita`, and pair `accesskit_atspi_common` with `accesskit_unix` on Linux.
- For mirrors or offline builds, prefer Git URL rewriting (`[net] git-fetch-with-cli = true` + `git config url.<mirror>.insteadOf https://github.com/anomalyco/rune`) or `cargo vendor` so `Cargo.lock` stays consistent.

### Rune CLI (`rune-cli`)

Installable cross-platform CLI (`cargo install --git https://github.com/anomalyco/rune --rev <dev-rev> rune-cli`):

- `rune new <name>` — scaffolds a pinned Rune project with `[patch.crates-io]`, `hot` feature, `rune.toml`, live-patchable `src/view.rs`, and a headless test.
- `rune dev` — live function-body hot patching via `dx` `0.7.10` + `subsecond::HotFn` on macOS/Linux (falls back automatically to watch-and-restart `cargo run` when `dx` is absent or on Windows).
- `rune check` — checks URL, `rev`, `[patch.crates-io]`, `Cargo.lock`, optional `--wasm-bindgen-cli`, and runs `cargo check`.
- `rune doctor` — checks `rustc`, `cargo`, platform libraries, `dx` status, and project pins.

### Platform Build Prerequisites

- **macOS:** Xcode Command Line Tools; native Metal backend (`metal-backend`) is default-on with precompiled `.metallib` shaders.
- **Windows:** MSVC toolchain (`x86_64-pc-windows-msvc`) needs Visual Studio C++ build tools. GNU toolchain (`x86_64-pc-windows-gnu`) additionally requires MSYS2 MinGW-w64 `binutils` (`dlltool` + `as`) on `PATH`.
- **Linux:** `libxkbcommon-dev` and `libwayland-dev` (Debian/Ubuntu) or equivalents on Fedora/Arch; plus `libxkbcommon-x11-0` and `mesa-vulkan-drivers` for X11/Xvfb/software Vulkan. Wayland-only builds can disable default `x11` feature.
- **Web (`wasm32`):** `rustup target add wasm32-unknown-unknown`, Python 3.11+, and `wasm-bindgen-cli` matching the locked `wasm-bindgen` version. Disable `hot` and `native-file-dialog` on `wasm32`.
- **Android:** `aarch64-linux-android` / `x86_64-linux-android` targets, Android SDK/NDK, `kotlinc`, `keytool`, and Kotlin host classes (`dev.rune.RuneActivity`, `dev.rune.RuneView`).

---

## 3. Workspace Crate Layering

Apps normally depend on `rune` alone for core functionality; `crates/rune` re-exports the public APIs of the core stack beneath it:

| Layer | Crates | Role |
|---|---|---|
| Zero-Rune base | `rune-motion`, `rune-staging`, `rune-taffy`, `rune-highlights`, `rune-i18n`, `rune-notify`, `rune-register`, `procwatch` | Analytic springs/tweens, GPU staging, compact Taffy layout store, 80-language syntax lexers, CLDR i18n, OS notifications, distributed registration, process telemetry |
| Core stack (re-exported by `rune`) | `rune-core`, `rune-gpu`, `rune-image`, `rune-spell`, `rune-text`, `rune-edit`, `rune-media` | Tokens/themes/color/shapes/state machines/tasks/Live/Latest/dirs/prefs; Metal+wgpu backends; image decoding & atlas; OS spellcheck; Parley text shaping & Windfoil outlines; `TextEdit` rich editor & IME; audio/video & zero-copy `NativeSurface` |
| Umbrella core | `rune` | `El` tree, retained `Runtime<S>` / `RuntimeCore`, uber-quad GPU renderer & shaders, native window/overlay/embedded/web hosts, AccessKit accessibility, headless agent tooling |
| Companion crates | `rune-kit`, `rune-mermaid`, `rune-knobs`, `rune-fx`, `rune-light`, `rune-mac`, `rune-perf`, `rune-luau`, `rune-ref` | Generic themable component builders (`Kit`), 17 native Mermaid diagrams, live tuning knobs, custom compositor effects/lighting, macOS bundle helpers, bounded perf recording, sandboxed Luau scripting, CPU reference renderer |

### Key `rune` and `rune-kit` Cargo Features

- **`rune` defaults:** `accessibility`, `dbus`, `embedded-fonts`, `hunspell`, `metal-backend`, `ogg-audio`, `png`, `svg`, `wayland-csd-title`, `web-video`, `x11`.
- **`rune` opt-in features:**
  - `tooling` — enables headless CLI flags (`--snap`, `--tree`, `--script`, `--trace`, etc.) in **release** builds (always enabled in debug builds).
  - `keys-overlay` — enables `--keys` and `--pointer` visual overlays in release builds.
  - `native-file-dialog` — native Open/Save/Folder dialogs (`rfd` on macOS, Win32 `IFileDialog`, XDG FileChooser portal via `dbus`). Disallowed on `wasm32`.
  - `hot` — live function-body hot patching (`subsecond`). Disallowed on `wasm32`.
  - `webgl` — WebGL2 fallback on `wasm32` when WebGPU is absent.
  - `windows-system-material` — Windows 11 per-element behind-window blur (`DWMWA_USE_HOSTBACKDROPBRUSH`).
  - `avif` — native AVIF still decoding via `rav1d`.
  - `frame-profile` — headless frame-phase profiling instrumentation.
- **`rune-kit` features:** `syntax` (default), `markdown`, `mermaid`, `math` (sandboxed LaTeX via `wasmi`/Web Worker).

---

## 4. Core Runtime, State, and Frame Pipeline

### Single-Thread Frame Model (Today)

Rune executes input dispatch, `poll`, view commits, Taffy layout, motion sampling, instance building, and GPU submission synchronously on one thread (the UI/main thread in windowed apps, or the calling thread in headless runs).

Each frame (`RuntimeCore::frame_step`):
1. **Clock & catch-up:** Advances logical clock and catches up active motion tracks so retargets preserve exact `(position, velocity)`.
2. **Wakes, timers, `poll`, and queued input:** Fires due wake deadlines, runs `AppSpec::poll`, processes queued input and `&mut S` handlers. If non-`live_only` handlers mutate state, `poll` runs again (up to 4 follow-up rounds) before commit.
3. **Commit (`measure` → `apply`):** Runs only when state, tracked layout reads, viewport size, or virtual windows changed. Calls `view(&S, &mut Cx<S>) -> El`, flattens nodes into retained storage, shapes/measures text via Parley, solves Taffy layout at target state, and reconciles `rune_motion::Scene`, growth stacks, scroll viewports, live bindings, and exiting nodes.
4. **Motion & paint (`step_motion` → `build`):** Advances springs, scroll momentum, reveals, and text flights without re-running `view`, emitting flat 128-byte `#[repr(C)]` `Instance` records and paint-order hit-test lists.
5. **GPU render & present:** Uploads dirty atlas/instance buffers via `rune-staging`, encodes passes (uber-quad `Classic`/`Windfoil`/`Lcd`, isolated layers, backdrop blurs, `NativeSurface` video, custom `Compositor`), submits, and presents (or reads back pixels headlessly).

**Critical rule:** Views declare target styles and structure on state commits; **animation never runs through `view`**. At rest, an idle window draws nothing and makes zero GPU submissions.

### State Ownership and Concurrency Patterns

- **Plain Rust state `S`:** Owned by `Runtime<S>`. Handlers (`.on_press(|s: &mut S| ..)`, `.on_press_tx(|s, tx| ..)`, `.on_drag(|s, drag, tx| ..)`) mutate `S` between frames.
- **Explicit state machines (`rune::machine`):** Model modal, timed, and async lifecycles with an `enum State` (carrying only phase-valid data) and a pure `fn step(state: &mut State, event: Event) -> Effects<Effect>`, fencing async replies and timers with `Seq` / `Attempt` tokens so stale responses are ignored.
- **Debounced/latest-wins background queries (`rune::Latest<T>`):** Runs blocking/network work on a bounded shared worker pool, drops stale in-flight answers, wakes the UI via `Waker`, and delivers the latest answer in `AppSpec::poll`.
- **General background tasks & services (`rune::task`):** `rune::task::spawn`, `rune::task::spawn_after`, and `rune::task::serve(name, rx, handler)` run work off the UI thread (shared thread pool / dedicated thread natively; microtasks / JSPI fibers on `wasm32`).
- **External threads & async runtimes (`AppHandle<S>`):** Obtain `let handle = app.handle();` before `app.run()`. Any background thread (e.g., Tokio runtime, WebSocket client, IPC daemon reader) can push state mutations safely via `handle.update(|s, tx| ..)` or `handle.update_if(|s, tx| -> bool)` (return `false` when nothing visible changed to avoid redundant commits).
- **High-frequency values (`Live<T>`, `LiveText`):** Bind continuous values (scroll, zoom, pan, meters, rotation) via `El::live_opacity`, `El::live_offset`, `El::live_scale`, `El::live_rotation`, `El::live_text` and mark pure live handlers with `Tx::live_only()` so `view` does not re-run.

### Startup and Performance Hygiene

- Call `rune::prewarm_gpu()` first in `main` on macOS when appropriate.
- Defer non-visual startup work (network fetches, indexing, tray setup, secondary windows) to `App::on_ready` (runs after frame 1).
- Land immediate post-launch state within the first second using `tx.instant()` so launch remains still without jarring initial motion.
- Never perform file I/O (`std::fs` open/read/write/stat/rename) or blocking network calls inside `view`, `poll`, or frame callbacks.
- Return `true` from `AppSpec::poll` and `AppHandle::update_if` **only** when state read by `view` changed.
- Use `Cx::layout_size` / `Cx::layout_with` instead of reading full rects during scroll to avoid per-frame view rebuilds.
- Use `El::virtual_rows` / `El::virtual_items` for large collections and `rune::memo` for expensive, rarely changing subtrees.

---

## 5. Entry Points, Layout, Text, Theming, and Accessibility

### Entry Points and Windows

- **`AppSpec<S>`:** Construct with `AppSpec::new(title, (w, h), init, view)` and struct-update syntax (`..AppSpec::new(..)`), setting optional `scenes`, `min_size`, `fonts`, `families`, `setup`, `poll`, `on_key`.
- **`App<S>`:** Wrap `App::new(spec)` to configure lifecycle and OS hooks:
  - `.init(|| ..)` (capture handles/channels in initial state)
  - `.handle()` → `AppHandle<S>`
  - `.on_ready(..)`, `.on_close_request(..)`, `.on_quit_request(..)`, `.on_close(..)`, `.on_quit(..)`, `.on_reopen(..)`, `.on_power(..)`
  - `.on_open_url(..)`, `.on_open_files(..)`, `.on_open_args(..)`
  - `.windowless()`, `.keep_running()`, `.release_gpu_when_closed()`
  - `.menu(..)`, `.tray(..)`, `.shortcuts(..)`
  - `.window(WindowSpec)` (independent state) or `.shared_window(SharedWindowSpec<S>)` (secondary window sharing primary state `S`)
  - `.overlay(OverlaySpec)` (non-activating always-on-top panel)
  - `.compositor(..)` (custom GPU render passes)
  - `.color_scheme(..)`, `.window_backdrop(..)`, `.cpu_first(..)`, `.playground(..)`, `.settle_ready(..)`, `.dev_state(save, restore)`, `.args(..)`
  - `.run()` / `.try_run()`
- **Multi-window factory:** `rune::run_windows` / `rune::run_windows_with` for display-aware multi-window topologies.

### Elements and Taffy Layout Gotchas

Builders: `col()`, `row()`, `el()`, `grid()`, `text(..)`, `text_input(..)`, `rich(..)`, `positioned_text(..)`, `canvas(..)`, `spacer()`, `hairline()`, `rule()`, `icon(..)`, `effect(..)`.

Critical layout rules (Taffy 0.15 over `rune-taffy::LayoutStore`):
- Every element defaults to `display: flex`, `position: relative`, `flex-shrink: 0`, `box-sizing: border-box`.
- `col()` is flex-column; `row()`, `el()`, and `text()` are flex-row.
- Borders paint inside the box with zero layout width unless `.border_layout()` is set.
- **Scroll-in-flex rule:** `.grow(g)` sets `flex: g 1 0` (`flex-basis: 0`). A scrollable child (`.scroll(ScrollSpec { .. })`) inside an unbounded auto-height ancestor collapses to `0 pt`. Always bound an ancestor's height (`.h(..)` or `.h_full()`) and place `.min_h(0.0)` on intermediate flex columns above the scroll viewport.
- **Text truncation:** `.shrink()`, `.truncate()`, `.truncate_middle()`, `.truncate_head()`, and `.truncate_fade()` set `flex-shrink: 1` and lower automatic `min-width` to `0`.
- **Key stability:** Always attach explicit `.key(..)` strings to stateful, animated, list, modal, and testable nodes; scope keys (`"sidebar/item-42"`) to avoid colliding with component internals. Check `--tree` `warnings` for duplicate keys.
- **Overlays & stacking:** Use `.anchored*` / `.anchored_in(key)` / `.anchored_fit` for popovers/menus, `.sticky_top`/`.sticky_bottom`/`.sticky_left` for sticky headers, and `rune_kit::root(body, layer)` to mount overlay content above base surfaces without ancestor clipping.

### Theming and `rune-kit`

- **Brand-free theming:** `rune::Theme` (`Theme::from_json`), `rune::tok`, and `rune_kit::Kit` (`Palette`, `Elevation`, `Type`, `Radius`, `Motion`, `Glyphs`, `Metrics`).
- **Deriving or customizing an app's own palette:** Start from `Kit::from_palette(PaletteSeed { bg, fg, accent })` (OKLab perceptual contrast-checked derivation) or build a custom `Kit` directly from the migrated app's existing design tokens; override `k.metrics` for control heights, radii, and padding. Avoid imposing third-party example themes onto migrated applications.
- **Built-in `rune-kit` components:**
  - *Controls & indicators:* `Button`, `IconButton`, `Switch`, `SegmentedControl`, `Checkbox`, `RadioGroup`/`RadioItem`, `Slider`, `NumberField`, `ColorPicker`, `DatePicker`/`DateField`, `TimeField`/`DateTimeField`, `ShortcutRecorder`, `Badge`, `Keybind`, `Divider`, `Card`, `Accordion`, `Collapsible`, `Spinner`, `Loader`, `Progress`, `ProgressCircle`, `RollingText`, `LineChart`, `BarChart`, `ScrollBar`.
  - *Inputs & editors:* `Field` + `TextInput` / `TextArea` (wrapping `rune::TextEdit`, rich marks, `Mark::Pill`, line fills), `CodeEditor`.
  - *Overlays & menus:* `Dialog`, `Popover`, `HoverCard`, `Select`, `Combobox`/`PopupList`, `Menu`/`context_menu`, `Tooltip`, `Toast`/`ToastRegion`/`ToastStack`.
  - *App shell (`rune_kit::shell`):* `Page`, `SplitView`, `Sidebar`/`SidebarSection`/`SidebarRow`, `Toolbar`, `TabStrip`, `WindowTitlebar`.
  - *Data & documents:* virtualized `Tree`/`FileTree`, virtualized `Table`/`TableState` (sticky/resizable/sortable/frozen columns), `DiffView`, `SortableList`, `ZoomPan`/`Canvas`/`ImageZoom`, `Markdown` (with `syntax`, `mermaid`, `math` features).

### Text, Key Routing, and Accessibility

- **`TextEdit` (`rune-edit`):** Single-line, multi-line, and rich text (inline `Mark`s, `Mark::Pill`, blocks, multi-caret, bounded undo, HTML clipboard), native IME on macOS, Windows, Wayland, Android, and web, plus OS spellchecking (`rune-spell`).
- **Key routing priority (first consumer wins):**
  1. Active IME preedit (`Return`/`Escape` stay in IME)
  2. `App::on_key_capture` (window-wide capture, skipped during IME)
  3. Active `El::key_layer` / `El::key_layer_up`
  4. `El::on_key_preview` (outermost-first down to focused element)
  5. `El::on_key` / `El::on_key_any` (innermost-first bubble; skipped while text field focused)
  6. `default_button()` on unmodified `Return`
  7. Focused field `on_input_key`, then unmodified `Escape` closing topmost `El::on_escape`
  8. Unfocused `App::on_key`
  9. Built-in focus navigation (`Escape` modal dismiss, `Tab`/`Shift+Tab`, arrows for sliders/`focus_group`, `Space`/`Return`)
  10. Focused `TextEdit` editing & clipboard shortcuts
  11. Focused `App::on_key` fallback
  12. Read-only `selectable(true)` copy (`Cmd/Ctrl+A`, `Cmd/Ctrl+C`)
  13. Viewport paging (`PageUp`/`PageDown`/`Home`/`End`)
- **Accessibility:** AccessKit (VoiceOver, UIA/Narrator/NVDA, AT-SPI/Orca) is enabled by default (`accessibility` feature), plus a semantic DOM mirror on web. Set `El::role`, `El::label` (required for icon-only buttons and inputs), `.key(..)` automation IDs, state attributes (`checked`, `expanded`, `selected`, `disabled`), and `El::on_a11y_action` for composite widgets (`listbox`, `tree`, `grid`, `menu`, `tablist`).

### Persistence, Directories, and Credentials

- **`rune::dirs::AppDirs`:** Standard OS config, data, cache, state, logs, home, and downloads paths. Respects `RUNE_DIRS_ROOT` for isolated test runs. Returns `None` on `wasm32`.
- **`rune::prefs::Prefs`:** Atomic JSON key-value store (`prefs.json` in config dir natively; `localStorage` under `rune.prefs.<app_id>` on web; `Prefs::memory()` for tests; respects `RUNE_PREFS_DIR` / `RUNE_DIRS_ROOT`). Keep writes off the hot frame loop.
- **`rune::credentials::Credentials`:** OS keychain (macOS/iOS Keychain, Windows Credential Manager, Linux Secret Service via `dbus` feature). Blocking API—**always call off the UI thread** (`task::spawn` / `Latest`). Automatically uses an in-memory store in headless runs and under `RUNE_CREDENTIALS=memory`. Returns `CredentialError::Unsupported` on web, Android, and Linux without `dbus`.

---

## 6. Implemented Today vs. Target Roadmap Matrix

Verify changes against the pinned revision's `ARCHITECTURE.md` and `PLAN.md`. As of the reference snapshot:

| Area | Built Today | Target / Not Yet Built |
|---|---|---|
| **Desktop hosts (macOS, Windows, Linux)** | Native windows (`winit`), native Metal (macOS) + `wgpu` (D3D12/Vulkan/WARP) + `CpuFirst`, menus, trays, overlays, global shortcuts, clipboard, drag-out/drop-files, file dialogs, credentials, AccessKit, IME | Dedicated display-link render thread over serializable command channel (currently single UI thread) |
| **Rendering & graphics** | 128-byte uber-quad SDF pipeline (`Classic`, `Windfoil`, `Lcd`), isolated layers, backdrop blur, native materials (macOS glass/vibrancy, opt-in Win11 Mica/Acrylic, Wayland blur), custom `Compositor`, zero-copy video | `vello_gpu` sparse strips for arbitrary complex vector art; Display P3 wide-gamut rendering |
| **Text & editing** | Parley shaping + two-tier wrap cache, Windfoil/CoreGraphics/ClearType smoothing, `TextEdit` (rich marks, pills, multi-caret, undo, HTML clipboard), native IME (macOS, Windows, Wayland, Android, web) | Rope/`sum_tree` backing for very large (50+ KB) single-field documents; iOS `UITextInput` native handles/loupe |
| **Web (`wasm32`)** | WebGPU + optional WebGL2 + `CpuFirst` 2D canvas, DOM a11y mirror, hidden `<textarea>` IME, `App::canvas_id` / `web_island` / `web_document`, `--html` static first-frame export, `Prefs` via `localStorage` | `hot` and `native-file-dialog` unsupported; no `Credentials::system`; no system font discovery (must bundle or fetch via `App::font_url`) |
| **Android** | JNI `RuneActivity`/`RuneView` + `LayerHost` over `ANativeWindow`, touch, IME, clipboard, handle-based SAF document picker (`Tx::pick_file`/`pick_files`/`pick_save_file`) | Path-based file dialogs refused; `Credentials::system` unsupported |
| **iOS** | UIKit `RuneView` (`CAMetalLayer`) + `LayerHost` + `CADisplayLink`, multi-touch, safe-area/keyboard insets, dark mode, background/foreground lifecycle | `UITextInput` soft keyboard/selection, VoiceOver AccessKit bridge, `UIPasteboard`, `UIFeedbackGenerator`, split-process Mac-to-iPhone dev mode |
| **Hot reload & dev tooling** | `rune dev` (`subsecond::HotFn` function-body patching ~1–8 s on macOS/Linux; watch-and-restart on Windows); headless `--snap`, `--tree`, `--script`, `--trace`, `--strip`, `--video`, `--html`, `--desktop`; `App::playground`; `rune-ref` CPU oracle | ≤50 ms live token reload, ≤100 ms AST literal reload without recompile, runtime shader reload, live inspector socket over running window, deterministic session record/replay files |
