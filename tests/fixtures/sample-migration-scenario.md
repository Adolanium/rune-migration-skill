# Sample Migration Scenario (Documentation-Level Dry Run)

> **Transparency Notice:** This fixture is a **simulated, documentation-level dry run** against a fictional reference application (**PulseDesk**). It validates that an AI coding agent following `SKILL.md`, `references/*.md`, and `templates/*.md` has every operational instruction, architectural rule, and verification check required to plan and execute a real Rune migration without gaps or contradictions. No real application was compiled or migrated as part of this fixture.

---

## 1. Fictional Target Codebase: PulseDesk

**Application:** PulseDesk — a cross-platform desktop incident-triage workbench for on-call engineering teams.

**Baseline Repository Layout:**
```text
pulsedesk/
├── backend/                   # Node.js 22 + Express + PostgreSQL + WebSocket server (deployed remotely)
│   ├── src/routes/            # REST endpoints: /api/auth, /api/incidents, /api/runbooks, /api/comments
│   ├── src/ws/                # Authenticated WebSocket stream for live incident updates
│   └── migrations/            # PostgreSQL schema migrations (18 tables)
└── desktop/                   # Electron 33 + React 19 + TypeScript + Tailwind + Zustand
    ├── electron/main.ts       # BrowserWindow, Tray, native Menu, globalShortcut, safeStorage, deep links (pulsedesk://)
    ├── electron/preload.ts    # contextBridge IPC for keychain, notifications, local SQLite draft cache
    ├── electron/drafts.ts     # SQLite database (better-sqlite3) at userData/drafts.sqlite (schema v3)
    └── src/                   # React SPA
        ├── store/             # Zustand stores (auth, incidents, filters, activeModal)
        ├── domain/            # Incident SLA countdown math, Markdown comment validation, severity rules
        ├── api/               # REST client + WebSocket reconnect client
        └── views/             # 5 screens: Sign-In, Incident Queue, Incident Detail, Runbooks, Settings
```

**Key Functional & Non-Functional Requirements:**
- Remote Node.js + PostgreSQL backend serves multiple clients (desktop + mobile + webhooks) and **must remain untouched**.
- OAuth2 PKCE login via system browser returning to `pulsedesk://auth/callback`; refresh tokens stored in OS keychain (previously Electron `safeStorage`).
- Real-time incident updates over WebSocket; debounced search across 25,000+ incidents.
- Unsaved comment drafts persisted locally in existing `drafts.sqlite` (schema v3) and survive app crashes/restarts.
- Desktop integrations: custom frameless titlebar with macOS traffic lights, system tray (hide on window close), native OS notifications for Sev-1 pages, `Cmd/Ctrl+K` command palette, `Cmd/Ctrl+Shift+P` global shortcut, and light/dark themes defined in `desktop/src/styles/tokens.css`.
- Target platforms: macOS, Windows, Linux.

---

## 2. Dry-Run Walkthrough Against `SKILL.md`

### Phase A: Codebase Reconnaissance

Following `SKILL.md` (Phase A) and `references/migration-workflow.md`:
1. **Manifests & build graph:** Inspected `backend/package.json` and `desktop/package.json`. Identified remote Node.js/Postgres backend vs. local Electron+React desktop client.
2. **Entry points:** `backend/src/index.ts` (remote server), `desktop/electron/main.ts` (Electron shell + tray + `pulsedesk://` protocol), `desktop/src/main.tsx` (React root).
3. **Data, API, and security boundaries:**
   - REST + WebSocket bearer token auth with OAuth2 PKCE.
   - `userData/drafts.sqlite` schema v3 (`drafts(incident_id TEXT PRIMARY KEY, body TEXT, updated_at INTEGER)`).
   - Security controls: PKCE verifier, TLS certificate validation, RBAC role gating on Sev-1 escalate/resolve actions, token redaction in logs.
4. **UI-to-logic coupling audit:**
   - SLA breach timer formatting and severity escalation validation rules live in `desktop/src/domain/` and partially inside React components (`IncidentDetail.tsx` disables Resolve unless post-mortem summary length >= 20 chars).
5. **Baseline capture:** Recorded baseline screenshots of all 5 screens (light + dark), empty/loading/error states, and existing Vitest domain test expectations into `templates/architecture-inventory.md`.

**Check:** Does `SKILL.md` + `templates/architecture-inventory.md` capture every detail cleanly? **Yes.**

---

### Phase B: Logic Preservation Classification

Following `SKILL.md` (Phase B) and `references/migration-mapping.md`:

| Subsystem | Category | Target / Boundary | Rationale |
|---|---|---|---|
| `backend/` (Node.js + Express + Postgres + WS) | **PRESERVE** | Unchanged remote service | Functioning multi-client backend; zero reason to rewrite. |
| `drafts.sqlite` schema v3 (`userData/drafts.sqlite`) | **PRESERVE** | Same SQLite file & v3 schema | Preserves existing user drafts across upgrade without data loss. |
| `desktop/src/domain/` (SLA math, escalation rules) | **PRESERVE** (extract) | Pure Rust `pulsedesk-domain` crate with matching unit tests | Small pure client rules; extracting with zero UI deps enables fast verification. |
| OAuth2 PKCE + RBAC + input validation | **PRESERVE** (rules) / **ADAPT** (transport) | `pulsedesk-transport` using system browser + `App::on_open_url` + off-thread `rune::credentials::Credentials::system` | Maintains identical security properties while removing Electron `safeStorage`. |
| `desktop/src/store/`, `api/`, `electron/drafts.ts` | **ADAPT** | Rune `State`, `rune::machine` state machines, background Tokio worker + `AppHandle::update_if`, `rune::Latest<T>` for search, off-thread `rusqlite` | Keeps UI thread 100% free of network/disk/keychain I/O. |
| `desktop/electron/main.ts` shell chrome (window, tray, menu, shortcuts) | **REPLACE** | `App`, `Chrome`, `App::tray`, `App::menu`, `App::shortcuts`, `App::keep_running`, `rune-notify` | Direct native Rune OS integrations replace Chromium shell. |
| `desktop/src/views/` + Tailwind/CSS | **REPLACE** | `pulsedesk-ui` Rune `El` views + custom `rune_kit::Kit` derived from `tokens.css` | Replaces DOM/CSS presentation while preserving PulseDesk's brand tokens. |

**Check:** Does `SKILL.md` prevent unnecessary backend rewrites and protect `drafts.sqlite`? **Yes.**

---

### Phase C: Rune Architecture Design

Following `SKILL.md` (Phase C), `references/rune-architecture.md`, and `templates/migration-plan.md`:

1. **Inspect pinned Rune rev:** Agent inspects `anomalyco/rune` at the target `dev` rev (`Cargo.toml` `[patch.crates-io]`, `rust-toolchain.toml`, `ARCHITECTURE.md`, `PLAN.md`, `crates/rune/README.md`, `crates/rune-kit/README.md`).
2. **Workspace layout (alongside untouched `desktop/`):**
   ```text
   pulsedesk/
   ├── backend/                     # Untouched
   ├── desktop/                     # Preserved until Phase F parity sign-off
   └── desktop-rune/
       ├── Cargo.toml               # Workspace root mirroring all Rune [patch.crates-io] pins
       ├── rune.toml                # `rune dev` watch/patch config
       └── crates/
           ├── pulsedesk-domain/    # SLA math, comment validation, pure rune::machine auth/sync FSMs
           ├── pulsedesk-transport/ # HTTP/WS Tokio worker, SQLite v3 adapter, off-thread Credentials
           └── pulsedesk-ui/        # AppSpec, PulseDesk Kit theme, views, scenes, headless tests
   ```
3. **Key Rune architectural mappings verified against `references/rune-architecture.md`:**
   - **Entry & lifecycle:** `App::new(spec)` with `.keep_running()`, `.tray(..)`, `.menu(..)`, `.shortcuts(..)`, `.on_open_url(..)` (for `pulsedesk://auth/callback`), `.on_close_request(..)` (hide to tray or warn on dirty edits), `.on_ready(..)` (start WebSocket & initial fetch after frame 1; land initial queue with `tx.instant()`).
   - **State & machines:** Root `State` holds `Route` (`SignIn`, `Queue`, `Incident(IncidentId)`, `Runbooks`, `Settings`), incident store, `TableState` / `El::virtual_rows` for 25k+ rows, `TextEdit` for comment composer, and `rune::machine` FSMs for OAuth PKCE flow and WebSocket reconnect backoff (`Seq`/`Attempt` tokens).
   - **Search:** `rune::Latest<SearchResult>` runs debounced queries off-thread and wakes `AppSpec::poll`.
   - **Theme:** Extract exact hex/OKLCH palette and font metrics from `desktop/src/styles/tokens.css` into `theme.rs` building a PulseDesk-specific `rune_kit::Kit` (light + dark).
   - **Overlays:** `rune_kit::root(body, layer)` for `Cmd/Ctrl+K` command palette (`Dialog` + `Combobox`/`PopupList`), context menus (`Menu`), and `ToastStack`.
4. **Risk register documented before coding:**
   - *Risk 1 (High):* Electron `safeStorage` ciphertext is incompatible with native OS keychain format → **Mitigation:** Document one-time re-authentication on first launch of the Rune client (never silently delete legacy Electron store; keep Electron client functional until cutover).
   - *Risk 2 (High):* Electron `userData/drafts.sqlite` path differs from `AppDirs::data()` → **Mitigation:** Detect legacy Electron `userData/drafts.sqlite` on startup off-thread and either open it in place or copy non-destructively with a `.bak` backup, keeping schema v3 unchanged.
   - *Risk 3 (Medium):* Linux Wayland global shortcut `Cmd/Ctrl+Shift+P` requires `dbus` feature and compositor GlobalShortcuts portal support → **Mitigation:** Enable default `dbus`, degrade gracefully with in-window shortcut + status message when portal is unavailable, and document in limitations.
   - *Risk 4 (Low):* Single-field multi-megabyte runbook notes could hit Rune's non-rope `TextEdit` reshape cost (**Target** in `PLAN.md`) → **Mitigation:** Render read-only runbooks with `rune_kit::Markdown` (feature `markdown`) and keep comment drafts bounded to normal comment sizes.

**Check:** Are all Rune APIs grounded in verified upstream APIs, and are **Target** limitations handled honestly? **Yes.**

---

### Phase D: Incremental Implementation

Following `SKILL.md` (Phase D) and `references/migration-workflow.md`:
- **Checkpoint 1:** Scaffold `desktop-rune/`, mirror `[patch.crates-io]`, run `rune check` + `cargo check` (zero unused-patch warnings), run baseline `--snap` and `--tree`.
- **Checkpoint 2:** Implement PulseDesk light/dark `Kit` tokens and font bundle; inspect `--snap` in `--theme dark` and `--theme light`.
- **Checkpoint 3:** Build `SplitView`/`Sidebar`/`Toolbar` shell, `Chrome` with macOS traffic lights (verified via `--chrome`), route switching, and `Cmd/Ctrl+K` palette.
- **Checkpoint 4–5 (First vertical slice):** Implement Incident Queue (virtualized `Table` / `El::virtual_rows` with bounded flex height + `.min_h(0.0)`, `Latest` search, empty/loading/error states) + Incident Detail (Markdown runbook + `TextEdit` comment composer with 20-char Resolve validation + local SQLite draft save off-thread). Verify via `App::headless_runtime` tests and `--snap`/`--tree`/`--script` before starting remaining views.
- **Checkpoint 6:** Migrate Sign-In (OAuth PKCE), Runbooks, Settings, Tray/Menus, and Sev-1 notifications.
- **Checkpoint 7:** Connect live staging Node.js backend + WebSocket stream; audit frame-loop I/O (zero `std::fs` on UI thread) and idle `--trace`.
- **Checkpoint 8:** Keep `desktop/` intact until Phase F parity checklist passes completely.

---

### Phase E: UI Reconstruction

Following `SKILL.md` (Phase E) and `references/migration-workflow.md`:
- **Visual identity:** Recreate PulseDesk's light and dark themes directly from `desktop/src/styles/tokens.css` (brand accent, severity status colors, monospace timestamps, compact triage density) without substituting an unrelated design system.
- **All UI states:** Reconstruct idle, loading skeleton, empty queue (with filter-reset CTA), populated 25k-row virtualized queue, offline/reconnecting banner, 20-char comment validation error, and Sev-1 escalation confirmation dialog.
- **Keys & accessibility:** Assign explicit `.key(..)` identifiers to every interactive control (`search-input`, `incident-row-<id>`, `resolve-button`, `command-palette`), attach `.label(..)` to all toolbar icon buttons and inputs, mark sensitive tokens `secure`, and preserve full keyboard navigation (`Tab`/`Shift+Tab`, arrow keys in queue/palette, `Escape` modal dismissal, `Cmd/Ctrl+K`).
- **Motion & Reduced Motion:** Use analytic `Spring` transitions for drawer/modal presence and respect `Cx::reduced_motion()` without frame-loop view timers.

---

### Phase F: Verification and Parity Plan

Following `SKILL.md` (Phase F), `references/verification.md`, and `templates/parity-checklist.md`:
1. **Hygiene:** `rune check`, `cargo check --all-targets`, `cargo clippy --all-targets`, `cargo test` (with `RUNE_DIRS_ROOT` and `RUNE_CREDENTIALS=memory`).
2. **Registered `AppSpec::scenes`:** `sign-in`, `queue-empty`, `queue-loading`, `queue-populated`, `queue-error`, `detail-populated`, `detail-validation-error`, `palette-open`, `settings-dark`.
3. **Headless CLI commands planned:**
   ```sh
   cargo run -p pulsedesk-ui -- --list-scenes
   cargo run -p pulsedesk-ui -- --scene queue-populated --theme dark --size 1280x800 --scale 2 --settle --snap out/queue-dark.png
   cargo run -p pulsedesk-ui -- --scene queue-populated --chrome --settle --tree out/queue-tree.json
   cargo run -p pulsedesk-ui -- --script scripts/triage-resolve.json --frames 60 --every 4 --cols 5 --strip out/triage-strip.png
   cargo run -p pulsedesk-ui -- --script scripts/triage-resolve.json --frames 90 --trace out/triage-trace.jsonl
   ```
4. **Key parity assertions:**
   - `out/queue-tree.json` has `"warnings": []`, `"animating": false`, valid AccessKit roles/labels on all toolbar icon buttons, and `secure: true` on any sensitive fields.
   - `out/triage-trace.jsonl` settles to `quality.animating == false` with zero idle frames.
   - Live staging test verifies OAuth PKCE login, WebSocket live incident arrival, Sev-1 escalation RBAC enforcement, and reading pre-existing Electron `drafts.sqlite` v3 records across restart.
5. **Honest limitations recorded:** One-time re-login required on Electron → Rune cutover due to `safeStorage` format difference; Linux Wayland global shortcut requires compositor portal support.

---

## 3. Dry-Run Audit Conclusion

This documentation-level dry run confirms that `SKILL.md` and its progressive-disclosure references provide complete, consistent, non-contradictory guidance across all six phases (Reconnaissance → Classification → Design → Incremental Implementation → UI Reconstruction → Verification) using only verified upstream `anomalyco/rune` concepts.
