# Architectural Mapping to Rune

Architectural reasoning for migrating existing applications into Rune without rewriting working business logic or forcing rigid 1:1 framework translation.

---

## 1. Preserve-First Architectural Boundaries

Before mapping UI concepts, establish where the existing backend and business logic will live. Choose the least invasive boundary that preserves functionality and reliability:

| Existing Architecture | Default Preservation Strategy | When to Adapt into Rust |
|---|---|---|
| Remote HTTP/REST, GraphQL, gRPC, or WebSocket backend (Node.js, Python, Go, Java, .NET, Ruby, Rust) | **PRESERVE verbatim.** Rune connects as a native HTTP/WS/gRPC client off the UI thread. | Never rewrite a functioning remote backend merely to migrate the UI. |
| Electron app with heavy Node.js Main process (local DB, SDKs, plugin host, file watchers, local server) | **PRESERVE as a local sidecar/daemon** speaking localhost HTTP, JSON-RPC, Unix socket, or named pipe to the Rune UI, managed across app start/quit. | Port individual utilities to Rust only where Node IPC causes measurable bottlenecks or where pure Electron shell APIs map directly to native Rune APIs. |
| Existing Rust app (`egui`, `iced`, `gpui`, `slint`, `dioxus`, `gtk-rs`, Tauri backend) | **PRESERVE domain, storage, and service crates verbatim.** Split UI into a dedicated Rune crate consuming the existing domain crate. | Keep Tokio/async workers on a background runtime thread; bridge to Rune via channels + `AppHandle::update_if` or `Waker` + `poll`. |
| Pure frontend SPA with domain logic tangled in components/hooks | **EXTRACT clean domain/service seams first.** Separate validation, state transitions, and API contracts from view rendering; port pure domain logic into a Rune-free Rust `domain` module. | Only port logic that genuinely lives on the client; keep server-side rules on the server. |
| Local SQLite, LevelDB, JSON config, or file-based user data | **PRESERVE existing schema and file formats.** Read/write the exact same schema or provide a documented, reversible migration adapter. | Never alter on-disk schemas silently; keep backups and backwards-compatibility checks. |

---

## 2. Prioritized Source Frameworks

### 2.1 React, TypeScript, and JavaScript SPAs (Including Next.js Client Surfaces)

Reason from architecture rather than translating JSX line-by-line:

| Source Concept | Rune Architectural Equivalent | Guidance & Caveats |
|---|---|---|
| Component tree & JSX | Pure view functions `fn(&S, &mut Cx<S>) -> El` + `rune-kit` builders | Keep views pure and deterministic; pass read-only slices `&S` or sub-structs rather than mutating inside `view`. |
| `useState`, `useReducer`, Redux, Zustand, MobX, Jotai | Single owned app state `S` + explicit `rune::machine` state machines | Collapse boolean flag clusters (`isLoading`, `isOpen`, `hasError`, `retryTimer`) into typed enums with `Attempt` fencing tokens. Store widget-owned state (`TextEdit`, `TableState`, `ComboboxState`, `DatePickerState`) in keyed fields on `S`. |
| `useEffect`, React Query, SWR, polling timers | `App::on_ready` (startup loads), `rune::Latest<T>` (debounced/cancellable search & fetches), `rune::task::spawn`/`serve` + `AppHandle::update_if` or `poll` + `Waker` | Never perform I/O inside `view`. Cancel stale responses with `Latest<T>` or `Attempt` tokens. Use `tx.instant()` for immediate post-launch hydration. |
| React Router, TanStack Router, Next.js App Router | Typed `enum Route` + navigation stack (`Vec<Route>`) inside `S` + `App::on_open_url` for deep links | If an existing Next.js app also owns server API routes or SSR data loaders, **preserve the server** and point the Rune client at its API endpoints. On `wasm32`, `App::same_tab_router` can intercept same-tab links. |
| CSS, Tailwind, CSS Modules, styled-components | App-specific `rune_kit::Kit` (from `Kit::from_palette` or custom tokens) + Taffy flex/grid builders (`col()`, `row()`, `grid()`) | Extract exact hex/OKLCH colors, font sizes, line heights, radii, and spacing from existing CSS variables/Tailwind config to preserve brand identity. Remember Taffy defaults (`flex-shrink: 0`; scrollable flex columns require bounded ancestor height + `.min_h(0.0)`). |
| CSS transitions, Framer Motion, React Spring | Analytic springs (`Spring::new(duration, bounce)`), `El::motion`, `Transition`, `El::matched` (shared-element flight), `Live<T>` + `Tx::live_only()` | Views declare target poses only; retained tracks animate between commits without re-running `view`. Respect `Cx::reduced_motion()` (Rune automatically maps spatial motion to fades). |
| React Portals, floating popovers, modals, toasts | `rune_kit::root(body, layer)` + `Dialog`, `Popover`, `Menu`, `Select`, `Tooltip`, `ToastStack`, and `El::anchored*` | Collect overlays into a `Vec<El>` layer mounted at root so they paint above siblings and escape overflow clipping. |
| Virtualized lists (`react-window`, TanStack Virtual) | `El::virtual_rows` / `El::virtual_items`, `rune_kit::Table`, `rune_kit::Tree` | Build row elements inside the virtualization closure so unmounted rows incur zero allocation. Use `rune::memo` for heavy stable subtrees. |
| Controlled inputs, rich editors (`contentEditable`, TipTap/ProseMirror) | `TextEdit` (`rune-edit`), `rune_kit::Field` + `TextInput` / `TextArea`, `CodeEditor` | `TextEdit` supports inline `Mark`s, atomic `Mark::Pill` chips, paragraph blocks, multi-caret, undo, and HTML clipboard. For multi-megabyte single documents, note that rope backing is still a Rune **Target**—consider chunked/virtualized block models. |
| `localStorage` / `sessionStorage` / IndexedDB | `rune::prefs::Prefs` (settings) or local SQLite / `AppDirs::data()` (structured offline data) | Perform disk reads/writes off the UI thread; use `RUNE_DIRS_ROOT` / `Prefs::memory()` in tests. |
| Browser Auth (cookies, OAuth redirect, Web Crypto) | Preserve existing OAuth/OIDC/backend auth; store tokens off-thread in `rune::credentials::Credentials::system` (desktop) and handle callbacks via loopback listener or `App::on_open_url` custom scheme | Never log secrets; preserve PKCE, token rotation, CSRF/origin validation, and session revocation semantics. |
| `window.matchMedia`, ResizeObserver, Clipboard, File input | `Cx::system_dark()`, `Cx::reduced_motion()`, `Cx::layout_size()` / `Cx::layout_with()`, `Tx::copy()` / `Tx::request_paste()`, `Tx::pick_file` / `Tx::open_files` | Avoid reading full layout rects during scroll (`Cx::layout_size` prevents unnecessary view commits). |

### 2.2 Electron Applications

Separate **Electron shell chrome** (usually **REPLACE**) from **Node.js domain/backend logic** (often **PRESERVE** or carefully **ADAPT**):

| Electron Subsystem | Rune Mapping | Migration Strategy |
|---|---|---|
| `BrowserWindow` (single or multi-window) | `App<S>`, `WindowSpec`, `SharedWindowSpec<S>`, `rune::run_windows` | Use `SharedWindowSpec<S>` when secondary windows inspect/edit the primary app state `S`; use `WindowSpec` when windows own independent state. |
| Frameless window, `titleBarStyle: 'hidden'`, `trafficLightPosition`, `-webkit-app-region: drag` | `Chrome { full_size_content, traffic_lights, drag_regions }`, `El::window_drag()`, `El::window_resize()`, `rune_kit::shell::WindowTitlebar` | Check `--chrome` headlessly to verify zero UI elements overlap macOS traffic lights. |
| Floating panels / HUDs / spotlight launchers | `App::overlay` (`OverlaySpec`, non-activating `NSPanel` / `wlr-layer-shell` / Win32 topmost tool window) or `WindowOptions::launcher_panel` | Verify platform behavior on macOS, Windows, Wayland, and X11; note Wayland layer-shell fallbacks. |
| `Menu`, `Menu.buildFromTemplate`, context menus | `App::menu` (`MenuItem`), `Tx::popup_menu`, `rune_kit::Menu` / `context_menu` | Wire native macOS/Windows/Linux menu actions to the same command enum used by keyboard shortcuts. |
| `Tray`, background app lifetime | `App::tray` (`TraySpec`), `App::windowless()`, `App::keep_running()`, `App::release_gpu_when_closed()` | Replicate "close window hides to tray" via `App::keep_running` and `App::on_close_request`. |
| `globalShortcut` | `App::shortcuts` (`Shortcut`, `GlobalShortcutEvent`) | Note Linux Wayland requires the `dbus` feature (GlobalShortcuts portal); X11 requires `x11`. |
| `dialog.showOpenDialog` / `showSaveDialog` / `showMessageBox` | `Tx::open_file` / `open_files` / `save_file` / `open_folder` (`native-file-dialog` feature), `Tx::pick_file` (handle-based, Android-safe), `MessageDialog` | Enable `rune` feature `native-file-dialog` on desktop targets only (compile-error on `wasm32`). |
| `safeStorage` / `keytar` | `rune::credentials::Credentials::system` (always off the UI thread) | Plan explicit token handoff or re-authentication if legacy `safeStorage` ciphertext format differs from native keychain entries; never silently lose user sessions without warning. |
| `app.getPath('userData')` | `rune::dirs::AppDirs::new(app_id)` | **Data preservation check:** Electron's `userData` path may differ from `AppDirs` defaults. Either read the legacy directory directly or implement a safe, non-destructive import/migration step. |
| `protocol` / deep links / `requestSingleInstanceLock` | `App::on_open_url`, `App::on_open_files`, `App::single_instance`, `rune::url_schemes` | Preserve existing URI scheme routing and argument sanitization. |
| `ipcMain` / `ipcRenderer` / `preload.js` | **If Node sidecar preserved:** local authenticated loopback HTTP/WebSocket/IPC client off the UI thread.<br>**If logic moved to Rust:** typed in-process Rust service + channel + `AppHandle::update_if`. | Keep strict input validation and origin/token auth on any local sidecar socket so no other local process can abuse the sidecar! |
| `Notification` | `rune-notify` companion crate | Verify notification permissions and click-activation callbacks per OS. |
| `app.setLoginItemSettings` | `rune::login_item` (`set_login_item`, `login_item_status`) | Preserve user's existing launch-at-login preference. |
| Chromium DevTools / Playwright E2E tests | `App::playground`, `--tree`, `--snap`, `--script`, `--trace`, `App::headless_runtime` | Port E2E workflows into deterministic `--script` scenarios and `cargo test` headless suites. |

### 2.3 Existing Rust UI Applications (`egui`, `iced`, `gpui`, `Slint`, `Dioxus`, `GTK-rs`, `Tauri`)

Rust applications get the cleanest logic preservation path:

1. **Workspace extraction first:** Move all UI-independent domain models, business rules, database access, HTTP/gRPC clients, and background workers into a pure Rust library crate (e.g., `crates/<app>-core`) with zero UI crate dependencies. Keep existing unit tests passing.
2. **Tokio / async ecosystem integration:** Rune's frame loop is synchronous on the UI thread and does not require Tokio. If `<app>-core` uses Tokio, spawn a dedicated background Tokio runtime thread (or `std::thread` running `tokio::runtime::Runtime::block_on`), pass an `mpsc` command sender into Rune's state `S`, and send state updates back to Rune via `AppHandle<S>::update_if` (or an inbound channel + `Waker` drained in `AppSpec::poll`).
3. **Framework-specific shifts:**
   - **Tauri:** Keep all existing Rust `#[tauri::command]` business logic intact as plain Rust service functions (no WebView IPC bridge needed), preserve Tauri's app data directory compatibility, and replace the HTML/JS frontend with Rune views.
   - **Immediate mode (`egui`):** Replace per-frame imperative layout/animation loops with declarative keyed `El` trees, `Spring` transitions, and `Live<T>` values so idle windows perform zero work.
   - **Elm architecture (`iced`):** `Model` → `S`, `Message` → handler mutations or `rune::machine` `Event`, `Task`/`Command` → `rune::Latest` / `rune::task` / background worker effects, `view(&self)` → `fn(&S, &mut Cx<S>) -> El`.
   - **Retained / entity-based (`gpui`):** Replace `Entity<T>` / `Context<T>` handle graphs with plain owned Rust structs in `S` (no re-entrant borrow panics), explicit `.key(..)` identity, and `rune::machine` for stateful subcomponents.
   - **Declarative DSL (`Slint`) / Virtual DOM (`Dioxus`):** Replace `.slint` / `rsx!` templates with plain Rust functions returning `El` and explicit state transitions.

---

## 3. Extensible Guidance (Vue, Svelte, and Other Stacks)

Do not rely on framework-specific translation tables. Map any declarative UI stack using five structural invariants:

1. **Reactive state & computed values** (`ref`/`reactive`/`computed`, `$state`/`$derived`, Vuex/Pinia, Svelte stores) → single owned Rust struct `S`; compute cheap derived values in `view(&S, &mut Cx<S>)` and memoize expensive derived data explicitly on state transitions or via `rune::memo`.
2. **Templates, slots, and render props** → plain Rust helper functions taking data slices and child `El`s (or closures returning `El`).
3. **Directives, actions, and lifecycle hooks** (`onMounted`, `watch`, `use:action`) → `App::on_ready` for app startup, `El::on_mount` for mount lifecycle, `rune::machine` for timed/async state transitions, and `El` builder chains for styling/interaction.
4. **Teleports / portals / floating layers** → `rune_kit::root(body, layer)` + `.anchored*`.
5. **Backend / meta-framework layers** (Nuxt/SvelteKit server routes, Rails/Django/Laravel backends) → **PRESERVE the backend** completely; connect Rune over its existing HTTP/JSON/GraphQL/WebSocket API contract.

---

## 4. Common Rune Migration Anti-Patterns

Avoid these failure modes during architectural design and implementation:

- **Blocking the UI thread:** Never run `std::fs`, SQLite queries, synchronous HTTP calls, or `Credentials::system` inside `view`, `poll`, or event handlers. Offload via `rune::Latest`, `rune::task`, or a background worker thread + `AppHandle::update_if`.
- **Animating via `poll` timers or view re-runs:** Never drive smooth animations by ticking state on every frame when `Spring`, `Curve::tween`, `Transition`, or `Live<T>` + `Tx::live_only()` can animate natively without calling `view`.
- **Missing or colliding `.key(..)` values:** Dynamic list items, tabs, modals, and animated elements without unique keys break spring continuity, keyboard focus retention, and `--script` targeting. Inspect `--tree` `warnings` to catch duplicates.
- **Collapsed scroll containers:** A `.scroll(..)` inside a flex column without a bounded height ancestor and `.min_h(0.0)` on intermediate flex columns collapses to `0 pt`.
- **Always returning `true` from `poll` / `update_if`:** Returning `true` when nothing visible changed causes continuous redraws and burns CPU/GPU at rest.
- **Unauthenticated local sidecar sockets:** When preserving an Electron Node.js backend as a local daemon, bind strictly to loopback (`127.0.0.1` / Unix socket with `0600` permissions / named pipe ACL) and require a per-launch random bearer token so other local processes cannot invoke privileged operations.
- **Imposing a foreign design system:** Do not drop an unrelated example theme onto a migrated app; extract and apply the original application's colors, typography, spacing, and visual hierarchy.
