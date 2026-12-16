**Language:** [English](README.md) | **Español**

# Clínica Vitalis — Portal de Salud Multiplataforma e Historia Clínica Electrónica

[![CI](https://github.com/agusgonz/clinica-vitalis-front/actions/workflows/ci.yml/badge.svg)](https://github.com/agusgonz/clinica-vitalis-front/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.44.0-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.13.1-0175C2?logo=dart&logoColor=white)
![Architecture](https://img.shields.io/badge/Architecture-Clean%20MVVM-0EA5E9)
![Offline--First](https://img.shields.io/badge/Storage-SQLite%20%2B%20AES--256-10B981)

Aplicación cliente multiplataforma de salud e Historia Clínica Electrónica (Android, iOS y Web de escritorio) desarrollada con **Flutter**, **Material 3**, **SQLite + AES-256** y **Firebase Cloud Messaging**.

---

## Resumen Ejecutivo

Clínica Vitalis unifica la autogestión de pacientes, la administración operativa de turnos y el registro clínico en consultorio (HCE) sobre una única base de código. Resuelve la conectividad inestable en centros médicos y la protección de datos clínicos sensibles (PHI) mediante **caché local cifrada offline-first (SQLite + AES-256 en un Dart Isolate)**, **control de acceso basado en roles (RBAC)** y **sincronización resiliente en segundo plano**.

---

## Capacidades Principales por Rol

| Rol | Flujos Principales |
| :--- | :--- |
| **Paciente** | Autorregistro con validación de DNI, búsqueda por especialidad y profesional, reserva/cancelación de citas, visor de historia clínica estructurada de solo lectura (consultas, diagnósticos, indicaciones), acceso offline cifrado, recordatorios locales 24 h antes y alertas push FCM. |
| **Personal Administrativo** | Padrón de pacientes (alta y búsqueda), directorio médico (alta y edición de profesionales), gestión de agendas y disponibilidad, reserva en mostrador, reprogramación con manejo de conflictos `409 Conflict` y cancelación administrativa. |
| **Personal de Salud** | Agenda diaria del profesional, espacio de encuentro clínico, registro de signos vitales (`systolicBP > diastolicBP` y rangos fisiológicos), evolución estructurada SOAP, gestión de problemas médicos y preservación de borradores offline. |

---

## Visión General de Arquitectura

El sistema impone una arquitectura en capas estricta y unidireccional (**`View ➔ ViewModel ➔ Repository ➔ Service`**) sin dependencias cruzadas entre repositorios e inyección de dependencias explícita por constructor ensamblada en [`lib/main.dart`](lib/main.dart).

```mermaid
flowchart LR
    subgraph UI["Capa de Presentación (lib/ui/)"]
        V["Views (Widgets)\nMaterial 3 · ListenableBuilder"]
        VM["ViewModels (ChangeNotifier)\nLoadingStatus · Comandos"]
        V -->|Acciones de usuario| VM
        VM -->|Estado reactivo| V
    end

    subgraph Domain["Capa de Dominio (lib/domain/)"]
        M["Modelos Inmutables\ny Eventos Sellados"]
    end

    subgraph Data["Capa de Datos (lib/data/)"]
        R["Repositories (SSOT)\nCaché · Mapeo de Dominio"]
        S_HTTP["Http*Services\n(Dio + Interceptores)"]
        S_MOCK["InMemory*Services\n(USE_MOCK_API=true)"]
        S_LOCAL["Persistencia Local & Sync\nDAOs SQLite · SecureStorage · Workmanager"]
    end

    subgraph Core["Transversal (lib/core/)"]
        AES["CryptoIsolateService\n(AES-256-CBC en Isolate)"]
        BUS["ClinicalEventBus\ny AppCapabilities"]
    end

    subgraph External["Dependencias Externas"]
        API["API REST Clínica Vitalis (/api/v1)"]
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

### Stack Tecnológico y Justificación

| Área | Elección | Justificación Técnica |
| :--- | :--- | :--- |
| **Framework Cliente** | Flutter (`^3.13.1` Dart) | Base de código única para móvil (Android/iOS) y puestos web administrativos/consultorios con diseño adaptativo Material 3 (`NavigationBar` `< 600px`, `NavigationRail` `>= 600px`). |
| **Estado y DI** | `ChangeNotifier` nativo + DI por constructor | Evita acoplamiento a librerías pesadas o *service locators* globales; mantiene los ViewModels en Dart puro, altamente testeables con `mocktail`. |
| **Networking** | `Dio` + `AuthInterceptor` encolado | Centraliza cabecera JWT Bearer, renovación atómica de tokens en un `refreshApiClient` aislado, normalización de errores (`ApiException`) y sanitización de PHI/PII en logs (`SecureLoggingInterceptor`). |
| **Persistencia Local** | Esquema en 3 niveles (`FlutterSecureStorage`, `SharedPreferencesAsync`, `SQLite` / FFI) | Separa secretos/claves (KeyStore/Keychain) de preferencias atómicas y colecciones estructuradas (`appointments_cache`, `medical_documents_cache`, `clinical_drafts`, `notifications_inbox`), con fallback limpio en memoria para Web. |
| **Cifrado en Reposo** | `encrypt` (AES-256-CBC) en `Isolate` (`compute`) | Genera una clave de 256 bits por dispositivo con `Random.secure()` y ejecuta el cifrado fuera del hilo principal para evitar pérdida de cuadros (*jank*) protegiendo datos médicos en caché. |
| **Segundo Plano y Push** | `Workmanager`, `flutter_local_notifications`, `firebase_messaging` | Preserva borradores SOAP pendientes ante cierres de app con *backoff* exponencial frente a fallas transitorias y mantiene las notificaciones libres de diagnósticos sensibles. |

Para más detalles de diseño y *Architecture Decision Records* (`ADR-001`–`ADR-007`), consultá [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) y [`lib/README.md`](lib/README.md).

---

## Estructura del Proyecto

```text
clinica-vitalis-app/
├── .github/workflows/ci.yml    # CI automático: formato, análisis, tests, build Web y Docker
├── config/                     # Perfiles de compilación (--dart-define-from-file)
├── docs/
│   ├── ARCHITECTURE.md         # Arquitectura en capas, niveles de persistencia y ADRs
│   └── RUNBOOK.md              # Runbook operativo, health checks y playbooks de incidentes
├── lib/
│   ├── core/                   # AppCapabilities, AppPolicies, ClinicalEventBus, CryptoIsolate, Clock, AppLogger
│   ├── domain/                 # Entidades inmutables y jerarquías selladas AuthEvent / ClinicalEvent
│   ├── data/
│   │   ├── local/              # DatabaseHelper (SQLite/FFI/Web fallback) y DAOs parametrizados
│   │   ├── network/            # ApiClient (Dio), ApiException, interceptores Auth/Error/SecureLogging
│   │   ├── repositories/       # Repositorios como Única Fuente de Verdad (sin dependencias cruzadas)
│   │   └── services/           # Servicios stateless HTTP, Mock en memoria, FCM, notificaciones y Workmanager
│   ├── ui/                     # Módulos por funcionalidad (auth, home, appointments, my_appointments, doctors,
│   │                           # patients, medical_history, admin, health_staff, settings, core)
│   └── main.dart               # Composition Root de abajo hacia arriba y ciclo de vida
├── nginx/default.conf          # Configuración Nginx endurecida para SPA con /healthz
├── test/                       # 109 archivos de pruebas unitarias, DAOs, interceptores, ViewModels y widgets
├── Dockerfile                  # Imagen multi-stage Flutter Web -> Nginx Alpine
├── docker-compose.yml          # Levantamiento completo en 1 comando
└── Makefile                    # Comandos estandarizados de desarrollo y QA
```

---

## Inicio Rápido

### Opción A: Demo Web en Contenedor (Sin instalar Flutter SDK)

Levanta la aplicación Web completa con datos *seed* en memoria en `http://localhost:8080`:

```bash
docker compose up --build
```

> Para apuntar la versión Web en contenedor a una API REST real en lugar del modo mock:
> ```bash
> USE_MOCK_API=false API_BASE_URL=http://localhost:3000/api/v1 docker compose up --build
> ```

### Opción B: Flutter SDK Local (Modo Mock Independiente)

```bash
flutter pub get
flutter run -d chrome --dart-define-from-file=config/mock.json
```

*(O usando Make: `make setup && make run-mock`)*

### Opción C: Flutter SDK Local (Conectado a API REST)

```bash
flutter pub get
flutter run -d chrome --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

* **Emulador Android** apuntando a un backend en la máquina anfitriona: usar `API_BASE_URL=http://10.0.2.2:3000/api/v1`.
* **Dispositivo Android físico (USB)** apuntando a un backend local: ejecutar `adb reverse tcp:3000 tcp:3000` y usar `API_BASE_URL=http://localhost:3000/api/v1`.
* **Firebase Push (Opcional):** Copiar [`android/app/google-services.json.example`](android/app/google-services.json.example) a `android/app/google-services.json` para habilitar FCM; sin ese archivo el build omite el plugin de Google Services de forma segura. Ver [`android/README.md`](android/README.md) para firma release.

### Credenciales Demo (Modo Mock)

En modo debug mock (`flutter run` + `USE_MOCK_API=true`), la pantalla de login incluye un selector rápido de acceso demo. En compilaciones release o Docker, utilizá cualquiera de estas cuentas precargadas:

| Rol | Correo | Contraseña |
| :--- | :--- | :--- |
| **Paciente** | `maria.gonzalez@email.com` | `Password123!` |
| **Administrativo** | `admin@vitalis.com` | `Admin1234!` |
| **Personal de Salud (Cardiología)** | `carlos.mendoza@vitalis.com` | `Password123!` |
| **Personal de Salud (Med. General)** | `laura.fernandez@vitalis.com` | `Password123!` |

---

## Configuración y Variables de Entorno

Las variables se inyectan en tiempo de compilación mediante `--dart-define` o `--dart-define-from-file` (ver [`.env.example`](.env.example), [`config/mock.json`](config/mock.json) y [`config/dev.example.json`](config/dev.example.json)):

| Variable | Valor por Defecto | Descripción |
| :--- | :--- | :--- |
| `API_BASE_URL` | `http://localhost:3000/api/v1` | URL base de la API REST de Clínica Vitalis (`/api/v1`). |
| `USE_MOCK_API` | `false` (app) / `true` (Docker y `config/mock.json`) | Conmuta los servicios entre `Http*Service` y las implementaciones en memoria `InMemory*Service`. |
| `APP_PORT` | `8080` | Puerto expuesto en el host por `docker-compose.yml` para el contenedor Nginx Web. |

---

## Testing y CI/CD

El repositorio cuenta con **109 archivos de prueba** en `test/` cubriendo modelos de dominio, interceptores `Dio` (rotación de JWT y sanitización de PHI), DAOs SQLite (`sqflite_common_ffi` en memoria + prevención de inyección SQL), `CryptoIsolateService`, políticas de reintento de `WorkmanagerTaskService`, ViewModels y flujos de UI.

```bash
# Ejecutar verificación de formato, analizador estático y suite completa
make check

# O de forma individual:
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --coverage
```

Cada *push* y *pull request* hacia `main` ejecuta automáticamente estas validaciones más la compilación Web release y la verificación del contenedor Docker (`/healthz`) en [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

---

## Trade-offs y Lecciones Aprendidas

* **`ChangeNotifier` nativo + DI por constructor vs. contenedores con generación de código:** Evitar `riverpod`/`bloc` con `build_runner` mantuvo el grafo de dependencias explícito y aceleró los ciclos de prueba, a costa de un *Composition Root* extenso en `lib/main.dart`. El siguiente paso natural al escalar es modularizar `main.dart` en registradores por dominio.
* **`--dart-define` en compilación vs. archivos `.env` empaquetados como assets:** Incluir un `.env` dentro de los artefactos móviles/web expone configuración innecesaria y añade I/O asíncrono antes de inicializar `ApiClient`. Inyectar parámetros vía `--dart-define-from-file` mantiene la configuración explícita por entorno, asumiendo compilaciones independientes por ambiente.
* **Fallback SQLite en Web (`WebInMemoryTableStore`):** En lugar de introducir *workers* WASM de SQLite para navegadores de escritorio (donde los puestos administrativos suelen contar con red estable), la versión Web implementa un almacenamiento en memoria tras el mismo contrato DAO—intercambiando persistencia entre recargas de pestaña por builds simples sin dependencias WASM.
* **Notificaciones orientadas a privacidad y sanitización de logs:** Excluir diagnósticos del cuerpo de las notificaciones y redactar claves clínicas en `SecureLoggingInterceptor` evitó fugas accidentales de PHI en pantallas de bloqueo y consolas de depuración, confirmando que la privacidad debe residir en la infraestructura transversal y no en validaciones aisladas de UI.

---

## Índice de Documentación

| Documento | Descripción |
| :--- | :--- |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Arquitectura en capas, persistencia en 3 niveles y ADRs (`ADR-001`–`ADR-007`). |
| [`docs/RUNBOOK.md`](docs/RUNBOOK.md) | Observabilidad, sanitización de logs PHI, `flutter symbolize` y playbooks de incidentes. |
| [`lib/README.md`](lib/README.md) | Guía interna de arquitectura, inyección de dependencias, DAOs y eventos. |
| [`android/README.md`](android/README.md) | Configuración de build release, firma con keystore y ofuscación en Android. |

### Repositorios Relacionados

| Componente | Repositorio | Stack |
| :--- | :--- | :--- |
| **App Cliente (Este Repo)** | [`agusgonz/clinica-vitalis-front`](https://github.com/agusgonz/clinica-vitalis-front) | Flutter, Material 3, SQLite + AES-256, FCM |
| **API Backend REST** | [`agusgonz/clinica-vitalis-api`](https://github.com/agusgonz/clinica-vitalis-api) | Node.js, Express 4, MongoDB 7, Zod, JWT |
| **Infraestructura AWS** | [`agusgonz/clinica-vitalis-tf`](https://github.com/agusgonz/clinica-vitalis-tf) | Terraform, Packer Golden AMIs, VPC Multi-AZ, ALB |

---

## Licencia y Uso

© 2026 agusgonz — All rights reserved. Published for portfolio review only; no permission is granted to copy, modify, or redistribute without explicit authorization.
