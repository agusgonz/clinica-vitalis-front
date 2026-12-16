**Language:** **English** | [Español](README.es.md)

# Clínica Vitalis — Multi-Platform Healthcare Portal & EHR Client

[![CI](https://github.com/agusgonz/clinica-vitalis-front/actions/workflows/ci.yml/badge.svg)](https://github.com/agusgonz/clinica-vitalis-front/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.44.0-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.13.1-0175C2?logo=dart&logoColor=white)
![Architecture](https://img.shields.io/badge/Architecture-Clean%20MVVM-0EA5E9)
![Offline--First](https://img.shields.io/badge/Storage-SQLite%20%2B%20AES--256-10B981)

Multi-platform healthcare portal and Electronic Health Record (EHR) client (Android, iOS, and Desktop Web) built with **Flutter**, **Material 3**, **SQLite + AES-256**, and **Firebase Cloud Messaging**.

---

## Executive Summary

Clínica Vitalis bridges outpatient self-service, clinic administration, and point-of-care Electronic Health Record (EHR) workflows in a single codebase. It solves unreliable clinic connectivity and sensitive medical data (PHI) protection through an **offline-first encrypted cache (SQLite + AES-256 in a background Dart Isolate)**, **role-based access control (RBAC)** across three personas, and **resilient background synchronization**.

---

## Key Capabilities by Persona

| Role | Core Workflows |
| :--- | :--- |
| **Patient** | Self-registration with DNI validation, specialty & physician search, appointment booking/cancellation, read-only structured medical history (encounters, diagnoses, prescriptions), offline cached access, and 24h local appointment reminders + FCM push alerts. |
| **Administrative Staff** | Patient registry search & onboarding, physician directory management (create/edit practitioners), weekly/daily schedule administration, walk-in appointment booking, rescheduling with `409 Conflict` handling, and administrative cancellation. |
| **Health Staff (Practitioner)** | Daily patient agenda, clinical encounter workspace, physiological vitals capture (`systolicBP > diastolicBP` and range validation), structured SOAP notes, chained diagnosis management, and offline clinical draft preservation. |

---

## Architecture Overview

The application enforces a strict unidirectional layered architecture (**`View ➔ ViewModel ➔ Repository ➔ Service`**) with zero cross-repository coupling and pure constructor dependency injection assembled in [`lib/main.dart`](lib/main.dart).

```mermaid
flowchart LR
    subgraph UI["Presentation Layer (lib/ui/)"]
        V["Views (Widgets)\nMaterial 3 · ListenableBuilder"]
        VM["ViewModels (ChangeNotifier)\nLoadingStatus · Commands"]
        V -->|User intents| VM
        VM -->|Reactive state| V
    end

    subgraph Domain["Domain Layer (lib/domain/)"]
        M["Immutable Models\n& Sealed Events"]
    end

    subgraph Data["Data Layer (lib/data/)"]
        R["Repositories (SSOT)\nCache Policy · Mapping"]
        S_HTTP["Http*Services\n(Dio + Interceptors)"]
        S_MOCK["InMemory*Services\n(USE_MOCK_API=true)"]
        S_LOCAL["Local Storage & Sync\nSQLite DAOs · SecureStorage · Workmanager"]
    end

    subgraph Core["Cross-Cutting (lib/core/)"]
        AES["CryptoIsolateService\n(AES-256-CBC Isolate)"]
        BUS["ClinicalEventBus\n& AppCapabilities"]
    end

    subgraph External["External Dependencies"]
        API["Clínica Vitalis REST API (/api/v1)"]
        FCM["Firebase Cloud Messaging"]
    end

    VM --> R
    R -.-> M
    R --> S_HTTP
    R --> S_MOCK
    R --> S_LOCAL
    R --> AES
    VM --> BUS
    S_HTTP --> API
    S_LOCAL --> FCM
```

### Technical Stack & Rationale

| Area | Choice | Why This Choice |
| :--- | :--- | :--- |
| **Client Framework** | Flutter (`^3.13.1` Dart) | Single codebase targeting mobile (Android/iOS) and desktop clinical workstations (Web) with adaptive Material 3 layouts (`NavigationBar` `< 600px`, `NavigationRail` `>= 600px`). |
| **State Management & DI** | Native `ChangeNotifier` + Constructor DI | Eliminates heavy framework lock-in and global service locators; keeps ViewModels pure Dart and trivially testable with `mocktail`. |
| **Networking** | `Dio` + Queued `AuthInterceptor` | Centralizes JWT Bearer injection, single-flight token refresh via an isolated `refreshApiClient`, error normalization (`ApiException`), and PHI/PII log redaction (`SecureLoggingInterceptor`). |
| **Local Persistence** | 3-Tier Split (`FlutterSecureStorage`, `SharedPreferencesAsync`, `SQLite` / FFI) | Separates cryptographic keys/JWTs (KeyStore/Keychain) from scalar preferences and structured collections (`appointments_cache`, `medical_documents_cache`, `clinical_drafts`, `notifications_inbox`), with a clean in-memory fallback on Web. |
| **Payload Encryption** | `encrypt` (AES-256-CBC) in `Isolate` (`compute`) | Generates a per-device 256-bit key via `Random.secure()` and offloads cryptography off the UI thread to prevent frame drops while protecting cached PHI at rest. |
| **Background & Push** | `Workmanager`, `flutter_local_notifications`, `firebase_messaging` | Preserves unuploaded SOAP drafts across app restarts with exponential backoff on transient failures, while keeping lock-screen notifications free of clinical diagnoses. |

For deeper design details and Architecture Decision Records (`ADR-001`–`ADR-007`), see [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and [`lib/README.md`](lib/README.md).

---

## Project Structure

```text
clinica-vitalis-app/
├── .github/workflows/ci.yml    # Automated format, analyze, test, Web & Docker CI
├── config/                     # Compile-time profiles (--dart-define-from-file)
├── docs/
│   ├── ARCHITECTURE.md         # Layered architecture, persistence tiers & ADRs
│   └── RUNBOOK.md              # Operational runbook, health checks & incident playbooks
├── lib/
│   ├── core/                   # AppCapabilities, AppPolicies, ClinicalEventBus, CryptoIsolate, Clock, AppLogger
│   ├── domain/                 # Immutable entities & sealed AuthEvent / ClinicalEvent hierarchies
│   ├── data/
│   │   ├── local/              # DatabaseHelper (SQLite/FFI/Web fallback) & parameterized DAOs
│   │   ├── network/            # ApiClient (Dio), ApiException, Auth/Error/SecureLogging interceptors
│   │   ├── repositories/       # Single Source of Truth repositories (no cross-repo dependencies)
│   │   └── services/           # Stateless HTTP, In-Memory mock, FCM, local notifications & Workmanager services
│   ├── ui/                     # Feature modules (auth, home, appointments, my_appointments, doctors,
│   │                           # patients, medical_history, admin, health_staff, settings, core)
│   └── main.dart               # Bottom-up Composition Root & lifecycle wiring
├── nginx/default.conf          # Hardened SPA Nginx configuration with /healthz
├── test/                       # 109 unit, DAO, interceptor, ViewModel & widget test files
├── Dockerfile                  # Multi-stage Flutter Web -> Nginx Alpine image
├── docker-compose.yml          # One-command local evaluation stack
└── Makefile                    # Standardized developer & QA commands
```

---

## Quick Start

### Option A: Containerized Web Demo (No Flutter SDK Required)

Run the standalone Web app powered by seeded in-memory services on `http://localhost:8080`:

```bash
docker compose up --build
```

> To point the containerized Web build to a running REST API instead of mock mode:
> ```bash
> USE_MOCK_API=false API_BASE_URL=http://localhost:3000/api/v1 docker compose up --build
> ```

### Option B: Local Flutter SDK (Standalone Mock Mode)

```bash
flutter pub get
flutter run -d chrome --dart-define-from-file=config/mock.json
```

*(Or via Make: `make setup && make run-mock`)*

### Option C: Local Flutter SDK (Connected to REST API)

```bash
flutter pub get
flutter run -d chrome --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

* **Android Emulator** targeting a backend on your host machine: use `API_BASE_URL=http://10.0.2.2:3000/api/v1`.
* **Physical Android Device (USB)** targeting a local backend: run `adb reverse tcp:3000 tcp:3000` and use `API_BASE_URL=http://localhost:3000/api/v1`.
* **Firebase Push (Optional):** Copy [`android/app/google-services.json.example`](android/app/google-services.json.example) to `android/app/google-services.json` if you want FCM active; builds without it gracefully skip the Google Services Gradle plugin. See [`android/README.md`](android/README.md) for release signing.

### Demo Credentials (Mock Mode)

When running in debug mock mode (`flutter run` + `USE_MOCK_API=true`), the login screen provides a quick-fill demo selector. In release/Docker mock builds, sign in with any of these seeded accounts:

| Role | Email | Password |
| :--- | :--- | :--- |
| **Patient** | `maria.gonzalez@email.com` | `Password123!` |
| **Administrative** | `admin@vitalis.com` | `Admin1234!` |
| **Health Staff (Cardiology)** | `carlos.mendoza@vitalis.com` | `Password123!` |
| **Health Staff (General Med.)** | `laura.fernandez@vitalis.com` | `Password123!` |

---

## Configuration & Environment Variables

Compile-time variables are injected via `--dart-define` or `--dart-define-from-file` (see [`.env.example`](.env.example), [`config/mock.json`](config/mock.json), and [`config/dev.example.json`](config/dev.example.json)):

| Variable | Default | Description |
| :--- | :--- | :--- |
| `API_BASE_URL` | `http://localhost:3000/api/v1` | Base URL of the Clínica Vitalis REST API (`/api/v1`). |
| `USE_MOCK_API` | `false` (app) / `true` (Docker & `config/mock.json`) | Switches service bindings between `Http*Service` and seeded `InMemory*Service` implementations. |
| `APP_PORT` | `8080` | Host port exposed by `docker-compose.yml` for the Nginx Web container. |

---

## Testing & CI/CD

The repository includes **109 test files** across `test/` covering domain models, `Dio` interceptors (token refresh & PHI redaction), SQLite DAOs (`sqflite_common_ffi` in-memory + SQL injection resistance), `CryptoIsolateService`, `WorkmanagerTaskService` retry policies, ViewModels, and Material 3 widget flows.

```bash
# Run formatting check, static analyzer, and full test suite
make check

# Or execute individually:
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --coverage
```

Every push and pull request to `main` runs these checks plus Web release compilation and Docker container `/healthz` smoke verification via [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

---

## Trade-offs & Lessons Learned

* **Native `ChangeNotifier` + Constructor DI vs. Code-Generated State Containers:** Avoiding `riverpod`/`bloc` codegen kept the dependency graph transparent and onboarding fast, at the cost of a larger composition root in `lib/main.dart`. For further growth, modularizing `main.dart` into feature-scoped DI builders is the natural next step.
* **Compile-Time `--dart-define` vs. Runtime `.env` Assets:** Bundling `.env` assets inside mobile/web artifacts risks shipping environment files or adding async startup I/O before `ApiClient` initialization. Using `--dart-define-from-file` keeps configuration explicit at build time, while requiring separate builds per target environment.
* **Web SQLite Fallback (`WebInMemoryTableStore`):** Rather than pulling heavy WASM SQLite workers for desktop browsers where clinical workstations typically have stable LAN connectivity, the Web target uses an in-memory table store behind the same DAO contract—trading browser-refresh persistence for simpler builds and zero WebAssembly deployment constraints.
* **Privacy-First Notifications & Sanitized Logging:** Keeping diagnostic details out of notification payloads and redacting clinical keys in `SecureLoggingInterceptor` prevented accidental PHI exposure in OS lock screens and debug consoles, reinforcing that security controls belong in cross-cutting infrastructure rather than ad-hoc UI checks.

---

## Documentation Index

| Document | Description |
| :--- | :--- |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Layered architecture, 3-tier persistence & encryption, and ADRs (`ADR-001`–`ADR-007`). |
| [`docs/RUNBOOK.md`](docs/RUNBOOK.md) | Observability, PHI log sanitization, `flutter symbolize`, and incident playbooks. |
| [`lib/README.md`](lib/README.md) | Internal developer guide covering DI wiring, DAOs, and event bus contracts. |
| [`android/README.md`](android/README.md) | Android release build, keystore signing, and obfuscation instructions. |

### Related Repositories

| Component | Repository | Stack |
| :--- | :--- | :--- |
| **Client App (This Repo)** | [`agusgonz/clinica-vitalis-front`](https://github.com/agusgonz/clinica-vitalis-front) | Flutter, Material 3, SQLite + AES-256, FCM |
| **Backend REST API** | [`agusgonz/clinica-vitalis-api`](https://github.com/agusgonz/clinica-vitalis-api) | Node.js, Express 4, MongoDB 7, Zod, JWT |
| **AWS Infrastructure** | [`agusgonz/clinica-vitalis-tf`](https://github.com/agusgonz/clinica-vitalis-tf) | Terraform, Packer Golden AMIs, Multi-AZ VPC, ALB |

---

## License & Usage

© 2026 agusgonz — All rights reserved. Published for portfolio review only; no permission is granted to copy, modify, or redistribute without explicit authorization.
