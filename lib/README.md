# Clínica Vitalis — Application Architecture & Developer Guide (`lib/`)

This document describes the internal architecture, dependency injection wiring, persistence layers, event system, and build/verification commands for the **Clínica Vitalis** Flutter frontend (targeting **Android** and **Desktop Web**).

---

## 1. Layered Architecture (`View => ViewModel => Repository => Service`)

The codebase strictly follows Flutter's two-layer, four-part architecture:

```text
[ UI LAYER (lib/ui/) ]
   ├── View (widgets/)          Renders state via ListenableBuilder; dispatches user actions.
   └── ViewModel (view_models/) ChangeNotifier; holds LoadingStatus, formats UI data, runs commands.
          │
          ▼
[ DATA LAYER (lib/data/) ]
   ├── Repository               Single source of truth; maps raw payloads to domain models & manages cache/SQLite.
   └── Service                  Stateless external I/O (REST API via Dio, local notifications, FCM, prefs, workmanager).
```

### Directory Layout

| Directory | Responsibility |
| :--- | :--- |
| `lib/main.dart` | Composition root: instantiates storage, `ApiClient`, services, repositories, ViewModels, and lifecycle/notification listeners. |
| `lib/core/logging/` | `AppLogger` (Talker wrapper restricted to `kDebugMode`). |
| `lib/core/platform/` | `AppCapabilities` (technical platform checks using `kIsWeb` and `defaultTargetPlatform`) and `AppPolicies` (business/compliance rules). |
| `lib/core/services/` | `ClinicalEventBus` and `CryptoIsolateService` (AES-256 encryption/decryption in background `Isolate.run`). |
| `lib/core/time/` | Injectable `Clock` (`SystemClock`, `FixedClock`) for deterministic time-based rules and testing. |
| `lib/core/utils/` | Shared pure helpers such as `SyncTimeFormatter`. |
| `lib/domain/models/` | Immutable Dart domain entities (`Appointment`, `AuthUser`, `ClinicalEncounter`, `Doctor`, `DoctorSchedule`, `MedicalDocument`, `MedicalProblem`, `Patient`, `TimeSlot`, `AppNotification`). |
| `lib/domain/events/` | Sealed event hierarchies (`ClinicalEvent` and `AuthEvent`). |
| `lib/data/network/` | `ApiClient`, `ApiException` hierarchy, and interceptors (`AuthInterceptor`, `ErrorInterceptor`, `SecureLoggingInterceptor`). |
| `lib/data/local/` | `DatabaseHelper`, `SqliteDaoSupport`, and parameterized SQLite DAOs (`AppointmentsDao`, `MedicalDocumentsDao`, `ClinicalDraftsDao`, `NotificationsDao`). |
| `lib/data/services/` | Contracts and stateless implementations for HTTP (`Http*Service`), in-memory mocks (`InMemory*Service`), `LocalNotificationService` (`ILocalNotificationService`), `LocalReminderService` (`ReminderService`), `FirebasePushService`, `PreferencesService`, `ConnectivityService`, and `WorkmanagerTaskService`. |
| `lib/data/repositories/` | Repositories (`AuthRepository`, `AppointmentRepository`, `ClinicalEncounterRepository`, `MedicalHistoryRepository`, `MedicalProblemRepository`, `NotificationRepository`, `PatientRepository`). |
| `lib/ui/` | Feature-organized Views (`widgets/`), ViewModels (`view_models/`), shared `AppTheme`/`AppColors`, UI enums (`LoadingStatus`), and reusable widgets. |

### Architectural Rules

- **No cross-repository dependencies:** Repositories never depend on other repositories. ViewModels compose multiple repositories when a screen needs combined data.
- **No UI/platform leaks in ViewModels:** ViewModels do not import `BuildContext`, `Dio`, or platform plugins; they catch domain/network exceptions (`ApiException`, `TimeoutException`) and depend on repository/bus/capability abstractions.
- **Decoupled contracts & Mock mode:** Service contracts (e.g., `IAuthService`, `AppointmentService`, `ClinicalEncounterService`, `INotificationService`, `ILocalNotificationService`, `ReminderService`) have both real and fake/in-memory implementations so `--dart-define=USE_MOCK_API=true` and unit tests run without backend dependencies.

---

## 2. Dependency Injection in `lib/main.dart`

All runtime dependencies are wired explicitly via constructor injection inside `main()`:

1. **Capabilities, Policies & Event Bus:** `ConnectivityService`, `AppCapabilities`, `AppPolicies`, and `ClinicalEventBus`.
2. **Secure Storage, Crypto & Local Persistence:** `FlutterSecureStorage`, `CryptoIsolateService`, `DatabaseHelper`, the four DAOs (`AppointmentsDao`, `MedicalDocumentsDao`, `ClinicalDraftsDao`, `NotificationsDao`), `PreferencesService`, and token/draft secure storages.
3. **HTTP Client & Interceptors:**
   - Dedicated `refreshApiClient` (with `SecureLoggingInterceptor` and `ErrorInterceptor`) used by `AuthInterceptor` to refresh JWTs without circular interceptor locks.
   - Main `apiClient` configured with `[AuthInterceptor, SecureLoggingInterceptor, ErrorInterceptor]`.
4. **Services Selection (`USE_MOCK_API`):**
   - `const bool useMockApi = bool.fromEnvironment('USE_MOCK_API', defaultValue: false);`
   - Switches between `Http*Service` (Swagger `/api/v1`) and in-memory mock services.
5. **Repositories & ViewModels:** Repositories receive their service, DAO, crypto service, preferences service, capabilities, and clock. `AuthViewModel` restores the session (`restoreSession()`) before initializing notification listeners and launching the widget tree.
6. **Cache Purge on Logout / Session Expiration:** `clearAllRepositoryCaches()` clears in-memory caches, resets stateful ViewModels, purges all SQLite tables (`databaseHelper.clearAllTables()`), clears allow-listed preferences (`preferencesService.clear()`), and wipes `FlutterSecureStorage.deleteAll()`.

---

## 3. Persistence Architecture

Data persistence follows a strict three-tier split by sensitivity and structure:

### A. `flutter_secure_storage` (Secrets & Encryption Keys)
- Stores JWT `accessToken` and `refreshToken` (`SecureAuthTokenStorage`).
- Stores the randomly generated **256-bit AES device key** (`CryptoIsolateService`), never hardcoded in source code.

### B. `SharedPreferencesAsync` (`PreferencesService`)
- Uses exclusively `SharedPreferencesAsync` (legacy `SharedPreferences` is prohibited).
- Managed keys (`PreferencesService.allKeys`):
  - `last_login_email` (`String`, default `''`)
  - `onboarding_seen` (`bool`, default `false`)
  - `preferred_theme_mode` (`String`, default `'system'`)
  - `last_sync_appointments` (`int` epoch ms, default `0`)
  - `last_sync_history` (`int` epoch ms, default `0`)
- `clear()` uses `allowList: allKeys` so third-party SDK preferences remain untouched.

### C. SQLite (`DatabaseHelper` v1 + Parameterized DAOs)
- **Platform resolution:**
  - Android: native `sqflite` (`databaseFactory`).
  - Windows / Linux / macOS & unit tests: `sqflite_common_ffi` (`databaseFactoryFfi`, `inMemoryDatabasePath` in tests).
  - Web (`kIsWeb`): `WebInMemoryTableStore` fallback so browser execution and compilation remain clean.
- **Schema v1 Tables:**
  - `appointments_cache` (`AppointmentsDao`): stores upcoming/historical appointment summaries and AES-256 encrypted JSON payloads (`encrypted_payload`).
  - `medical_documents_cache` (`MedicalDocumentsDao`): stores clinical document metadata and AES-256 encrypted JSON payloads.
  - `clinical_drafts` (`ClinicalDraftsDao`): stores pending/in-progress clinical encounter drafts (vitals columns + AES-256 encrypted SOAP/encounter JSON payload).
  - `notifications_inbox` (`NotificationsDao`): stores the local notification inbox fed by scheduled appointment reminders and foreground/background FCM messages (`firebaseMessagingBackgroundHandler`), including local `is_read` state.
- **SQL Injection Prevention:** Every DAO query uses `?` placeholders and `whereArgs`; string interpolation in SQL statements is prohibited.

---

## 4. Event System (`ClinicalEventBus` & `AuthEvent`)

Two complementary broadcast event streams decouple cross-feature updates:

1. **`ClinicalEventBus` (`lib/core/services/clinical_event_bus.dart`):**
   - Filtered subscriptions via `eventBus.on<T>()`.
   - Sealed `ClinicalEvent` hierarchy (`lib/domain/events/clinical_events.dart`):
     - `AppointmentBooked(appointmentId)`
     - `AppointmentCancelled(appointmentId)`
     - `SessionExpired()`
     - `PatientRegistered(patientId)`
     - `MedicalRecordUpdated(patientId)`
     - `ClinicalEncounterCreated(encounterId, patientId)`
     - `DoctorScheduleUpdated(doctorId)`
2. **`AuthRepository.events` (`lib/domain/events/auth_events.dart`):**
   - Sealed `AuthEvent` hierarchy:
     - `TokenExpiringEvent(expiresInSeconds)`
     - `LoggedOutEvent(reason)`
     - `SessionExpiredEvent(message)`

All `StreamSubscription` instances created in ViewModels are cancelled in `dispose()`.

---

## 5. Build, Run & Verification Commands

### Pre-Commit Quality Pipeline (Mandatory)
```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

### Running Locally
```bash
# Mock mode (in-memory services, no backend required)
flutter run --dart-define=USE_MOCK_API=true

# Real REST API backend
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

### Release Builds
```bash
# Desktop Web
flutter build web --release

# Android APK with obfuscation & split debug symbols (requires android/key.properties)
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```
