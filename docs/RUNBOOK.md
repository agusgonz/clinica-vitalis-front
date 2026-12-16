# Operational Runbook — Clínica Vitalis Client

This runbook documents runtime dependencies, health verification, observability/symbolication, incident playbooks, and release/rollback procedures for the **Clínica Vitalis** multi-platform client (Desktop Web container + Android release APK).

---

## 1. Runtime Architecture & Dependency Matrix

| Component | Purpose | Failure Mode | Degraded / Fallback Behavior |
| :--- | :--- | :--- | :--- |
| **Web Nginx Container** (`nginx/default.conf`) | Serves static Flutter Web SPA, compression, security headers, `/healthz`. | Container crash or misconfigured SPA rewrite. | Docker/orchestrator restarts container on failed `HEALTHCHECK`. |
| **Clínica Vitalis REST API** (`API_BASE_URL`) | Auth, appointments, patients, practitioners, clinical encounters (`/api/v1`). | `5xx`, network loss, `408`/timeout (`10s` default in `ApiClient`). | Offline read-only fallback via encrypted SQLite cache (`AppointmentsDao`, `MedicalDocumentsDao`) + `OfflineBanner`. |
| **Firebase Cloud Messaging (FCM)** | Push alerts (`turnos_llamados`), silent sync triggers (`ExternalSyncRequested`). | Missing `google-services.json`, Play Services unavailable, token rotation. | App initializes cleanly (`firebaseInitialized = false`); foreground polling & `AppLifecycleListener` `onResume` keep views synced. |
| **Local SQLite + AES-256 Key** | Offline cache + `clinical_drafts` + `notifications_inbox`. | Key corruption or storage tampering. | `CryptoIsolateService.getOrCreateDeviceKey()` regenerates a fresh 256-bit key; `logout` / unrecoverable `401` purges all tables and keys. |
| **Android Workmanager** | Periodic/one-off background upload of `pending_soap_encounter` (`upload_soap_note`). | No network, expired/missing `accessToken`, `5xx`. | Returns `false` (`RecoverableBackgroundException` / `isTransientNetworkError`) to trigger exponential backoff while preserving drafts. |

---

## 2. Health Checks & Smoke Verification

### 2.1 Containerized Web SPA
```bash
# Container liveness/readiness endpoint (returns 200 "ok")
curl -fsS http://localhost:8080/healthz

# Verify SPA fallback & security headers
curl -sI http://localhost:8080/ | grep -E "HTTP/|X-Content-Type-Options|X-Frame-Options|Cache-Control"
```

### 2.2 Upstream REST API Connectivity
`AuthInterceptor` treats `GET /health` and `GET /availability` as public endpoints (no Bearer token required):
```bash
curl -fsS "${API_BASE_URL:-http://localhost:3000/api/v1}/health"
```
If the Web UI fails to authenticate against a real API (`USE_MOCK_API=false`), verify CORS headers (`Access-Control-Allow-Origin`, `Authorization` in `Access-Control-Allow-Headers`) on the backend for the Web origin (`http://localhost:8080`).

---

## 3. Observability, PHI Log Hygiene & Crash Symbolication

### 3.1 Client Logging Policy
* `AppLogger` (`lib/core/logging/app_logger.dart`) enables console output **only in `kDebugMode`**. Release builds suppress console logs.
* `SecureLoggingInterceptor` (`lib/data/network/interceptors/secure_logging_interceptor.dart`) redacts sensitive headers, query parameters (`dni`, `search`, `token`), and clinical/auth payload fields (`password`, `refreshToken`, `accessToken`, `vitals`, `soap`, `subjective`, `objective`, `assessment`, `diagnosis`, `reasonForVisit`, `systolicbp`, `diastolicbp`, `email`, `phone`, `birthdate`, `address`) with `[REDACTED_SENSITIVE_DATA]`.
* **Audit check before releases:** Never add raw `print()` or `debugPrint()` statements containing patient or token fields outside `AppLogger`.

### 3.2 De-obfuscating Android Release Stack Traces
Release APKs are compiled with `--obfuscate --split-debug-info=build/symbols`. Retain the `build/symbols/` directory per release tag to symbolize crash reports:
```bash
flutter symbolize -i crash_stacktrace.txt -d build/symbols/app.android-arm64.symbols
```

---

## 4. Incident Resolution Playbooks

### Playbook 1: Users Stuck in Authentication / `401` Refresh Loops
* **Symptoms:** Repeated `401` responses in API logs or unexpected forced logout during active use.
* **Diagnosis:**
  1. Verify `POST /api/v1/auth/refresh` availability and token TTL alignment on the backend.
  2. Inspect `AuthInterceptor` (`lib/data/network/interceptors/auth_interceptor.dart`): a single retry is marked with `options.extra['_retried'] = true`; `refreshApiClient` intentionally excludes `AuthInterceptor` to avoid deadlocks.
  3. Confirm transient network errors do **not** wipe local sessions: `AuthRepository.restoreSession()` only calls `forceClearSession()` on `UnauthorizedException`, preserving cached sessions on `NetworkConnectionException` / `TimeoutNetworkException`.
* **Resolution:** Restore backend `/auth/refresh` health or have affected users sign in again (which automatically rotates `accessToken`, `refreshToken`, and registers a fresh FCM token).

### Playbook 2: Clinical SOAP Drafts Not Syncing in Background (`upload_soap_note`)
* **Symptoms:** Practitioner saved an encounter offline, and the encounter does not appear on the backend after connectivity returns.
* **Diagnosis:**
  1. `WorkmanagerTaskService` (`lib/data/services/workmanager_task_service.dart`) checks `pending_soap_encounter` in encrypted storage.
  2. If `accessToken` is missing/empty, it throws `RecoverableBackgroundException` (returning `false` to Workmanager) so the draft is **never deleted** and retries with exponential backoff.
  3. If the backend returns `4xx` (`400`/`403`/`422`), `isTransientNetworkError()` returns `false`, marking the task non-recoverable to stop infinite retries.
* **Resolution:** Have the practitioner reopen the app while online—`AppLifecycleListener` (`onResume`) and foreground sync complement background workers—and verify backend encounter validation logs for any `4xx` payload rejection.

### Playbook 3: Missing Push Alerts (FCM) or 24h Appointment Reminders
* **Symptoms:** Patients do not receive office call alerts (`turnos_llamados`) or 24h reminders (`recordatorios_turnos`).
* **Diagnosis:**
  1. Check notification permissions in OS settings (the app degrades gracefully if denied).
  2. For Android builds, verify `android/app/google-services.json` was present at build time (Gradle logs a warning if absent) and check backend `POST /api/v1/notifications/fcm-token` registrations.
  3. Verify payload keys (`appointment_id` / `turno_id`, `silent`, `channel_id`) in FCM messages; background `data`-only messages are persisted locally by `firebaseMessagingBackgroundHandler` into `notifications_inbox`.
* **Resolution:** Re-trigger token registration by toggling session or verifying Firebase project credentials (`project_id` matching backend Firebase Admin SDK).

### Playbook 4: Corrupted Encrypted Local Cache / Shared Device Cleanup
* **Symptoms:** Decryption failures when reading cached appointments or medical history offline.
* **Diagnosis:** Device keystore mismatch or partial storage corruption.
* **Resolution:** Triggering `logout` executes `clearAllRepositoryCaches()` (`lib/main.dart`), which clears in-memory caches, truncates all 4 SQLite tables (`appointments_cache`, `medical_documents_cache`, `clinical_drafts`, `notifications_inbox`), clears allow-listed `SharedPreferencesAsync` keys, and wipes `FlutterSecureStorage`. Signing back in regenerates a clean 256-bit AES device key and rehydrates from the API.

---

## 5. Release, Rollback & Data Lifecycle Procedures

### 5.1 Web Container Rollback
1. Tag every release image explicitly (e.g., `clinica-vitalis-app:v0.1.0` alongside `:latest`).
2. To roll back immediately to a previous known-good version:
   ```bash
   docker tag clinica-vitalis-app:<previous_version> clinica-vitalis-app:local
   docker compose up -d --no-build
   curl -fsS http://localhost:8080/healthz
   ```
3. Notice `nginx/default.conf` sets `Cache-Control: no-store, no-cache, must-revalidate` on `index.html`, `flutter_bootstrap.js`, and `flutter_service_worker.js` so clients pick up rollbacks immediately without stale service-worker pinning.

### 5.2 Android APK Release & Rollback
1. Verify `android/key.properties` and `android/app/google-services.json` are present locally (never committed).
2. Build obfuscated release artifacts and archive `build/symbols/`:
   ```bash
   flutter build apk --release --obfuscate --split-debug-info=build/symbols
   ```
3. Android enforces monotonic `versionCode`; rollbacks require bumping `versionCode` in `pubspec.yaml` (`version: x.y.z+<build>`) over a reverted Git tag rather than downgrading an older `versionCode`.

### 5.3 Local PHI Data Retention & Purge Policy
* No server-side backup/restore is managed by this client repository; authoritative clinical data resides in the backend database.
* On the client, cached PHI is encrypted at rest with a per-device key and **ephemeral to the active authenticated session**: `logout()` and unrecoverable `401` events execute `clearAllRepositoryCaches()` to ensure zero residual patient data remains on shared devices.
