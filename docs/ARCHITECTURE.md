# Client Architecture & Engineering Decisions — Clínica Vitalis

This document captures the software architecture, module boundaries, data persistence strategy, and Architecture Decision Records (ADRs) for **Clínica Vitalis**, a multi-platform healthcare client (Android, iOS, and Desktop Web) built with Flutter.

---

## 1. Layered Unidirectional Architecture

The codebase enforces a strict unidirectional dependency flow:

```text
View (Widgets) ──▶ ViewModel (ChangeNotifier) ──▶ Repository (SSOT) ──▶ Service (Stateless I/O)
```

### Layer Responsibilities & Boundaries

| Layer | Location | Responsibilities | Strict Constraints |
| :--- | :--- | :--- | :--- |
| **UI / View** | `lib/ui/**/widgets/` | Renders Material 3 UI, reacts via `ListenableBuilder`, captures user input. | Never invokes repositories/services directly or contains business logic. |
| **ViewModel** | `lib/ui/**/view_models/` | Extends `ChangeNotifier`; holds `LoadingStatus`, formats presentation data, runs commands. | Never imports `BuildContext`, `Widget`, `Dio`, or platform plugins directly. |
| **Domain** | `lib/domain/` | Immutable domain entities (`models/`) and sealed event hierarchies (`events/`). | Pure Dart; zero dependency on UI or data transport layers. |
| **Repository** | `lib/data/repositories/` | **Single Source of Truth (SSOT)**; maps DTOs to domain models, coordinates memory/SQLite cache and offline fallback. | Never depends on other repositories or ViewModels. |
| **Service** | `lib/data/services/` | Stateless external I/O (`Http*Service` via `Dio`, `InMemory*Service` mocks, FCM, local notifications, Workmanager, preferences). | Stateless; holds no cache or business rules. |
| **Core** | `lib/core/` | Cross-cutting utilities: `AppCapabilities`, `AppPolicies`, `ClinicalEventBus`, `CryptoIsolateService`, `Clock`, `AppLogger`. | Platform-safe (`kIsWeb` / `defaultTargetPlatform`, never `dart:io` `Platform`). |

### Composition Root (`lib/main.dart`)

All dependencies are wired bottom-up via explicit constructor injection in `main()`:

1. Instantiate platform capabilities, policies, event bus, secure storage, crypto isolate service, SQLite `DatabaseHelper` + DAOs, and `PreferencesService`.
2. Configure two `ApiClient` (`Dio`) instances:
   - `refreshApiClient` (`SecureLoggingInterceptor`, `ErrorInterceptor`) dedicated to JWT refresh without recursive interceptor deadlocks.
   - Main `apiClient` (`AuthInterceptor`, `SecureLoggingInterceptor`, `ErrorInterceptor`).
3. Select real HTTP (`Http*Service`) vs mock (`InMemory*Service`) implementations via `--dart-define=USE_MOCK_API=true|false`.
4. Wire repositories, restore persisted session (`AuthViewModel.restoreSession()`), attach local/push notification handlers, and register periodic background sync (`Workmanager`).

---

## 2. Three-Tier Persistence & Encryption Strategy

Data persistence is partitioned strictly by sensitivity and access pattern:

1. **Secrets & Cryptographic Material (`flutter_secure_storage`)**
   - Stores JWT `accessToken` and `refreshToken` (`SecureAuthTokenStorage`).
   - Stores a 256-bit (32-byte) AES master key generated per device via `Random.secure()` (`CryptoIsolateService`), backed by Android KeyStore / iOS Keychain.
2. **Atomic User Preferences (`SharedPreferencesAsync`)**
   - `PreferencesService` manages allow-listed scalar preferences (`last_login_email`, `onboarding_seen`, `preferred_theme_mode`, `last_sync_appointments`, `last_sync_history`).
   - `clear()` operates exclusively over `allowList: allKeys` to avoid wiping third-party SDK state.
3. **Structured Offline Cache & Drafts (`SQLite` + AES-256 `Isolate`)**
   - `DatabaseHelper` initializes schema v1 (`appointments_cache`, `medical_documents_cache`, `clinical_drafts`, `notifications_inbox`) across native `sqflite` (Android/iOS), `sqflite_common_ffi` (desktop & in-memory unit tests), and `WebInMemoryTableStore` (`kIsWeb`).
   - All DAOs enforce parameterized queries (`?` placeholders with `whereArgs`) to prevent SQL injection.
   - Clinical payloads (`encrypted_payload`) are encrypted/decrypted with AES-256-CBC inside a background Dart `Isolate` (`compute`) to guarantee 0 UI frame drops.
   - Logging out or receiving an unrecoverable `401` triggers `clearAllRepositoryCaches()`, wiping in-memory caches, SQLite tables, allow-listed preferences, and `FlutterSecureStorage`.

---

## 3. Architecture Decision Records (ADRs)

### ADR-001: Single Cross-Platform Codebase with Flutter
- **Context:** Support mobile patients (Android/iOS) and desktop clinical/administrative workstations (Web) with consistent business logic and RBAC.
- **Decision:** Build a single Flutter codebase using adaptive Material 3 layouts (`width < 600` `NavigationBar` vs `width >= 600` `NavigationRail`) and `AppCapabilities` abstractions instead of `dart:io` platform checks.
- **Consequences:** 100% shared domain, networking, and state logic; web builds require an in-memory SQLite fallback and delegate background cron jobs to the backend.

### ADR-002: Native `ChangeNotifier` MVVM + Constructor Injection
- **Context:** Needed predictable state management, strict testability without global singletons, and minimal third-party lock-in.
- **Decision:** Adopt native `ChangeNotifier` + `ListenableBuilder` and explicit constructor DI in `main.dart` paired with `mocktail` / in-memory doubles.
- **Consequences:** Zero external state-management boilerplate and fast unit/widget tests; `main.dart` acts as a comprehensive composition root.

### ADR-003: Centralized `Dio` Client with PII/PHI Redaction
- **Context:** Clinical payloads and JWT credentials must never leak into console or crash logs.
- **Decision:** Centralize networking in `ApiClient` with `AuthInterceptor` (proactive refresh + single retry), `ErrorInterceptor` (typed `ApiException` mapping), and `SecureLoggingInterceptor` (redacts tokens, clinical SOAP fields, vitals, diagnoses, and sensitive query parameters), plus `AppLogger` restricted to `kDebugMode`.
- **Consequences:** Consistent error UX and strong log hygiene across all HTTP services.

### ADR-004: Dual-Net Offline Resilience & Background Sync
- **Context:** Mobile healthcare users frequently experience unstable connectivity inside clinics.
- **Decision:** Combine offline read-only encrypted SQLite snapshots (`OfflineBanner` + last-sync timestamp + mutation guards) with dual synchronization: deferred background upload of pending clinical drafts (`Workmanager`, 15-minute minimum cadence, exponential backoff on transient `5xx`/network errors, preserving drafts if `accessToken` is missing) and active foreground resync on app resume (`AppLifecycleListener`).
- **Consequences:** Clinical notes survive app termination and offline intervals without silent data loss.

### ADR-005: Client-Side RBAC & Secure Session Lifecycle
- **Context:** Three distinct user personas (`patient`, `administrative`, `healthStaff`) share one application binary.
- **Decision:** Route dynamically by normalized backend-issued role, persist tokens in hardware-backed secure storage, and differentiate network failures (preserve offline session) from `401 Unauthorized` (purge session and local PHI cache).
- **Consequences:** Prevents unauthorized UI navigation and protects cached patient data on shared devices.

### ADR-006: Privacy-Preserving Hybrid Notifications (Local + FCM)
- **Context:** Patients need 24-hour appointment reminders and real-time office call alerts without exposing diagnoses on lock screens.
- **Decision:** Decouple `ILocalNotificationService` (`flutter_local_notifications` + `timezone`) and `FirebasePushService` (`firebase_messaging`) behind `NotificationRepository`, persisting a local `notifications_inbox` in SQLite (including background FCM `data` messages) and omitting clinical/diagnostic details from notification bodies.
- **Consequences:** Reliable local reminders even offline, graceful degradation if push permissions are denied, and strict medical privacy on device lock screens.

### ADR-007: Inclusive Design & WCAG 2.1 AA Accessibility
- **Context:** Elderly and low-vision patients represent a core user segment.
- **Decision:** Enforce WCAG 2.1 AA color contrast ratios (`>= 4.5:1`), minimum `48x48 dp` touch targets, `MediaQuery.textScalerOf` tolerance up to `2.0x` via flexible layouts, keyboard focus traversal, and `VisualDensity.adaptivePlatformDensity`.
- **Consequences:** Prevents `RenderFlex` overflows under large system fonts and supports desktop keyboard/mouse ergonomics for staff.
