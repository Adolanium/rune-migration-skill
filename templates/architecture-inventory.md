# Architecture Inventory

> Produce this document during **Phase A (Codebase Reconnaissance)** and **Phase B (Logic Preservation Classification)** before designing or writing any Rune UI code.

## 1. Repository Metadata

| Field | Value |
|---|---|
| **Application Name** | _Application name_ |
| **Repository / Branch / Commit** | _Repo URL or path, branch, baseline commit SHA_ |
| **Primary Target Platforms** | _macOS / Windows / Linux / Web / Android / iOS_ |
| **Build & Test Commands (Baseline)** | _Commands verified to build and test the current app_ |
| **Visual/Behavioral Baseline Artifacts** | _Links or paths to baseline screenshots, recordings, or test logs_ |

---

## 2. Technology Stack & Entry Points

### Languages, Frameworks, and Tooling
- **Frontend / Presentation:** _Framework, version, styling system, bundler_
- **Desktop / Mobile Shell (if any):** _Electron / Tauri / Capacitor / native shell_
- **Backend / Services:** _Runtime, framework, transport (REST/GraphQL/gRPC/WS/IPC)_
- **Persistence / Databases:** _Remote DBs, local SQLite/IndexedDB/JSON files, cache dirs_
- **Test Suites:** _Unit, integration, E2E, visual/Storybook tests_

### Application Entry Points
| Entry Point | Path | Responsibility |
|---|---|---|
| _Primary UI / Shell boot_ | _e.g. `src/main.tsx`, `electron/main.ts`_ | _Window boot, CLI flags, deep links, lifecycle_ |
| _Backend / Sidecar boot_ | _e.g. `server/index.ts`_ | _HTTP/WS server, workers, DB connections_ |
| _Background workers / CLI_ | _e.g. `src/worker.ts`_ | _Sync, indexing, scheduled jobs_ |

---

## 3. Data Models, APIs, and Integrations

### Backend & External APIs
| Service / Integration | Protocol | Auth Mechanism | Contract / Schema Path | Notes |
|---|---|---|---|---|
| _Core API_ | _HTTPS REST / GraphQL / WS_ | _OAuth2 PKCE / Bearer / Cookie_ | _OpenAPI / `.proto` / client file_ | _Rate limits, retries, streaming_ |

### Local Storage & Database Schemas
| Store | Location / Engine | Schema Version / Migrations | Compatibility Constraints |
|---|---|---|---|
| _User config / prefs_ | _e.g. `userData/settings.json`_ | _v1_ | _Must remain readable across upgrade_ |
| _Local cache / DB_ | _e.g. SQLite `drafts.db`_ | _migrations folder_ | _Do not alter schema without migration plan_ |

### Authentication, Authorization, and Security Controls
- **Authentication flow:** _Login, OAuth redirect/loopback/custom scheme, token refresh, logout_
- **Secret storage:** _Keychain / `safeStorage` / encrypted file / memory-only_
- **Authorization & validation rules:** _RBAC checks, client + server validation, input sanitization_
- **Platform security boundaries:** _CSP, TLS pinning, sandbox boundaries, IPC allowlists_

---

## 4. UI Surface & Workflow Inventory

### Screens, Dialogs, and Shell Surfaces
| Surface | Entry Route / Trigger | Key Components & States | Keyboard Shortcuts / A11y |
|---|---|---|---|
| _Main workspace_ | _Default route_ | _Idle, loading, empty, populated, error_ | _Shortcuts, focus order, landmarks_ |
| _Dialogs / Modals / Menus_ | _Trigger action_ | _Validation, confirmation, Esc dismiss_ | _Focus trap, default button_ |
| _OS Shell (Tray / Menus / Overlays)_ | _App boot / global chord_ | _Menu items, badge, hide-to-tray_ | _Global shortcuts, platform deltas_ |

### Visual Identity & Design System
- **Themes supported:** _Light / Dark / System / High Contrast_
- **Color palette source:** _Path to CSS variables, Tailwind config, or token JSON_
- **Typography:** _Sans/mono font families, bundled font files, scale_
- **Spacing, radii, elevation, motion:** _Source files or documented tokens_

### UI-to-Logic Coupling Audit
List every place where business logic, validation, or data orchestration is currently embedded inside UI components or hooks:

| Source File / Symbol | Tangled Responsibility | Proposed Extraction Seam |
|---|---|---|
| _Path & symbol_ | _e.g. form validation + optimistic retry inside component_ | _Extract to pure `domain` module or preserve on backend_ |

---

## 5. Logic Preservation Classification (Phase B)

Classify every module and subsystem into **PRESERVE**, **ADAPT**, or **REPLACE**:

| Module / Subsystem | Path | Category (`PRESERVE` / `ADAPT` / `REPLACE`) | Integration Boundary / Target | Decision Rationale |
|---|---|---|---|---|
| _Backend API server_ | _e.g. `server/`_ | `PRESERVE` | _Unchanged; Rune connects over HTTPS/WS_ | _Functioning backend; no reason to rewrite_ |
| _Client state & routing_ | _e.g. `src/store/`_ | `ADAPT` | _Rune `S` + `rune::machine` + `enum Route`_ | _Presentation state moves to Rune; domain rules extracted_ |
| _React DOM views & CSS_ | _e.g. `src/components/`_ | `REPLACE` | _Rune `El` views + app-specific `rune_kit::Kit`_ | _Presentation layer targeted for native Rune migration_ |

---

## 6. Open Questions & Pre-Design Blockers

- _List any unclear workflows, undocumented API contracts, platform-only plugins, or missing test fixtures that must be resolved before Phase C._
