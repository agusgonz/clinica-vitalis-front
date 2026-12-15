import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/platform/app_capabilities.dart';
import 'core/platform/app_policies.dart';
import 'core/services/clinical_event_bus.dart';
import 'core/services/crypto_isolate_service.dart';
import 'data/local/appointments_dao.dart';
import 'data/local/clinical_drafts_dao.dart';
import 'data/local/database_helper.dart';
import 'data/local/medical_documents_dao.dart';
import 'data/local/notifications_dao.dart';
import 'data/network/api_client.dart';
import 'data/network/interceptors/auth_interceptor.dart';
import 'data/network/interceptors/error_interceptor.dart';
import 'data/network/interceptors/secure_logging_interceptor.dart';
import 'data/repositories/appointment_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/clinical_encounter_repository.dart';
import 'data/repositories/medical_history_repository.dart';
import 'data/repositories/medical_problem_repository.dart';
import 'data/repositories/notification_repository.dart';
import 'data/repositories/patient_repository.dart';
import 'data/services/appointment_service.dart';
import 'data/services/auth_token_storage.dart';
import 'data/services/clinical_draft_storage.dart';
import 'data/services/clinical_encounter_service.dart';
import 'data/services/connectivity_service.dart';
import 'data/services/firebase_push_service.dart';
import 'data/services/http_appointment_service.dart';
import 'data/services/http_auth_service.dart';
import 'data/services/http_clinical_encounter_service.dart';
import 'data/services/http_medical_history_service.dart';
import 'data/services/http_medical_problem_service.dart';
import 'data/services/http_notification_service.dart';
import 'data/services/http_patient_service.dart';
import 'data/services/in_memory_auth_service.dart';
import 'data/services/local_notification_service.dart';
import 'data/services/medical_history_service.dart';
import 'data/services/medical_problem_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/patient_encrypted_storage.dart';
import 'data/services/patient_service.dart';
import 'data/services/preferences_service.dart';
import 'data/services/workmanager_task_service.dart';
import 'domain/events/clinical_events.dart';
import 'domain/models/auth_user.dart';
import 'ui/admin/view_models/admin_appointments_view_model.dart';
import 'ui/admin/view_models/admin_home_view_model.dart';
import 'ui/admin/widgets/admin_home_screen.dart';
import 'ui/appointments/view_models/appointment_view_model.dart';
import 'ui/auth/view_models/auth_view_model.dart';
import 'ui/auth/widgets/login_screen.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/doctors/view_models/doctor_directory_view_model.dart';
import 'ui/doctors/view_models/doctor_schedule_view_model.dart';
import 'ui/doctors/widgets/doctor_schedule_modal.dart';
import 'ui/health_staff/view_models/clinical_encounter_view_model.dart';
import 'ui/health_staff/view_models/health_staff_home_view_model.dart';
import 'ui/health_staff/widgets/health_staff_home_screen.dart';
import 'ui/home/view_models/home_view_model.dart';
import 'ui/home/widgets/home_screen.dart';
import 'ui/medical_history/view_models/medical_history_view_model.dart';
import 'ui/medical_history/widgets/medical_history_modal.dart';
import 'ui/my_appointments/view_models/my_appointments_view_model.dart';
import 'ui/my_appointments/widgets/my_appointments_modal.dart';
import 'ui/patients/view_models/patient_registry_view_model.dart';
import 'ui/settings/view_models/settings_view_model.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void handleNotificationPayload(
  String payload, {
  AppointmentRepository? appointmentRepository,
  NotificationRepository? notificationRepository,
  MedicalHistoryRepository? medicalHistoryRepository,
  AuthViewModel? authViewModel,
  AppCapabilities? appCapabilities,
}) {
  if (authViewModel != null && !authViewModel.isAuthenticated) {
    return;
  }
  final userRole = authViewModel?.currentUser?.role;

  WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    final appRepo =
        appointmentRepository ??
        AppointmentRepository(
          service: AppointmentService(),
          capabilities: appCapabilities,
        );
    final notifRepo =
        notificationRepository ??
        NotificationRepository(
          service: NotificationService(),
          localNotificationService: LocalNotificationService(),
          capabilities: appCapabilities,
        );

    switch (userRole) {
      case UserRole.patient:
      case null:
        if (payload.contains('history') ||
            payload.contains('record') ||
            payload.contains('document')) {
          final historyRepo =
              medicalHistoryRepository ??
              MedicalHistoryRepository(
                service: const MedicalHistoryService(),
                capabilities: appCapabilities,
              );
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => MedicalHistoryModal(
              viewModel: MedicalHistoryViewModel(repository: historyRepo)
                ..load(),
            ),
          );
        } else {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => MyAppointmentsModal(
              viewModel: MyAppointmentsViewModel(
                repository: appRepo,
                notificationRepository: notifRepo,
              )..load(),
              appCapabilities: appCapabilities,
            ),
          );
        }
        break;
      case UserRole.administrative:
        showDialog<void>(
          context: context,
          builder: (_) => DoctorScheduleModal(
            viewModel: DoctorScheduleViewModel(repository: appRepo)..load(),
          ),
        );
        break;
      case UserRole.healthStaff:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Notificación recibida en consultorio: $payload'),
          ),
        );
        break;
    }
  });
}

/// Feature flag allowing fallback to in-memory mock services via
/// `--dart-define=USE_MOCK_API=true`.
const bool useMockApi = bool.fromEnvironment(
  'USE_MOCK_API',
  defaultValue: false,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final connectivityService = ConnectivityService();
  final appCapabilities = AppCapabilities(
    connectivityService: connectivityService,
  );
  const appPolicies = AppPolicies();
  final eventBus = ClinicalEventBus();

  const secureStorage = FlutterSecureStorage();
  const cryptoService = CryptoIsolateService(secureStorage: secureStorage);
  final databaseHelper = DatabaseHelper();
  final appointmentsDao = AppointmentsDao(databaseHelper);
  final medicalDocumentsDao = MedicalDocumentsDao(databaseHelper);
  final clinicalDraftsDao = ClinicalDraftsDao(databaseHelper);
  final notificationsDao = NotificationsDao(databaseHelper);
  final preferencesService = PreferencesService();

  final clinicalDraftStorage = SecureClinicalDraftStorage(
    storage: secureStorage,
    cryptoService: cryptoService,
  );
  final patientEncryptedStorage = SecurePatientEncryptedStorage(
    storage: secureStorage,
    cryptoService: cryptoService,
  );

  // 1. Storage & Local Services
  final tokenStorage = SecureAuthTokenStorage(storage: secureStorage);
  final localNotificationService = LocalNotificationService(
    capabilities: appCapabilities,
  );

  // 2. HTTP Client & Interceptors (declared before callbacks capture them)
  late final AuthRepository authRepository;
  late final AuthViewModel authViewModel;
  late final PatientRepository patientRepository;
  late final NotificationRepository notificationRepository;
  late final AppointmentRepository appointmentRepository;
  late final MedicalHistoryRepository medicalHistoryRepository;
  late final MedicalProblemRepository medicalProblemRepository;
  late final ClinicalEncounterRepository clinicalEncounterRepository;
  AppointmentViewModel? appointmentViewModel;

  Future<void> clearAllRepositoryCaches() async {
    patientRepository.clearCache();
    await notificationRepository.clearAllStorage();
    await appointmentRepository.clearAllStorage();
    await medicalHistoryRepository.clearAllStorage();
    medicalProblemRepository.clearCache();
    await clinicalEncounterRepository.clearAllStorage();
    appointmentViewModel?.reset();
    await clinicalDraftStorage.clearAllDrafts();
    await patientEncryptedStorage.clearAll();
    await databaseHelper.clearAllTables();
    await preferencesService.clear();
    await secureStorage.deleteAll();
  }

  final refreshApiClient = ApiClient(
    interceptors: [
      SecureLoggingInterceptor(),
      ErrorInterceptor(eventBus: eventBus),
    ],
  );
  final refreshAuthService = HttpAuthService(apiClient: refreshApiClient);

  final authInterceptor = AuthInterceptor(
    tokenStorage: tokenStorage,
    onRefreshToken: () async {
      final savedRefreshToken = await tokenStorage.readRefreshToken();
      if (savedRefreshToken == null || savedRefreshToken.trim().isEmpty) {
        return null;
      }

      final response = await refreshAuthService.refreshTokens(
        refreshToken: savedRefreshToken,
      );
      final tokensContainer = response['tokens'] is Map
          ? Map<String, dynamic>.from(response['tokens'] as Map)
          : response;
      final nextAccessToken =
          (tokensContainer['accessToken'] ?? tokensContainer['token'])
              ?.toString();
      if (nextAccessToken == null || nextAccessToken.trim().isEmpty) {
        return null;
      }

      final nextRefreshToken =
          tokensContainer['refreshToken']?.toString() ?? savedRefreshToken;
      await tokenStorage.writeTokens(
        accessToken: nextAccessToken,
        refreshToken: nextRefreshToken,
      );
      return nextAccessToken;
    },
    onTokenExpiring: (expiresInSeconds) {
      authRepository.notifyTokenExpiring(expiresInSeconds: expiresInSeconds);
    },
    onSessionExpired: () {
      if (!authRepository.isAuthenticated) {
        unawaited(authRepository.forceClearSession());
        return;
      }
      authRepository.notifySessionExpired();
      unawaited(clearAllRepositoryCaches());
      unawaited(authViewModel.handleSessionExpired());
    },
    retryInterceptors: [
      SecureLoggingInterceptor(),
      ErrorInterceptor(eventBus: eventBus),
    ],
  );

  final apiClient = ApiClient(
    interceptors: [
      authInterceptor,
      SecureLoggingInterceptor(),
      ErrorInterceptor(eventBus: eventBus),
    ],
  );

  // 3. Data Services
  final IAuthService authService = useMockApi
      ? InMemoryAuthService()
      : HttpAuthService(apiClient: apiClient);
  final IPatientService patientService = useMockApi
      ? const PatientService()
      : HttpPatientService(apiClient: apiClient);
  final INotificationService notificationService = useMockApi
      ? NotificationService()
      : HttpNotificationService(apiClient: apiClient);
  final AppointmentService appointmentService = useMockApi
      ? InMemoryAppointmentService()
      : HttpAppointmentService(
          apiClient: apiClient,
          preferGlobalAppointments: () =>
              authViewModel.currentUser?.role == UserRole.administrative,
          preferPractitionerAppointments: () =>
              authViewModel.currentUser?.role == UserRole.healthStaff,
        );
  final IMedicalHistoryService medicalHistoryService = useMockApi
      ? const MedicalHistoryService()
      : HttpMedicalHistoryService(apiClient: apiClient);
  final IMedicalProblemService medicalProblemService = useMockApi
      ? const MedicalProblemService()
      : HttpMedicalProblemService(apiClient: apiClient);
  final ClinicalEncounterService clinicalEncounterService = useMockApi
      ? InMemoryClinicalEncounterService()
      : HttpClinicalEncounterService(apiClient: apiClient);

  // Background Task Service Initialization (Workmanager)
  final backgroundTaskService = WorkmanagerTaskService(
    capabilities: appCapabilities,
  );
  try {
    if (!appCapabilities.runsInBrowser) {
      await backgroundTaskService.initialize(callbackDispatcher);
      await backgroundTaskService.registerPeriodicTask(
        uniqueName: 'periodic_encounter_sync',
        taskName: 'upload_soap_note',
        frequency: const Duration(minutes: 15),
      );
    }
  } catch (_) {}

  final firebasePushService = FirebasePushService();

  // 4. Repositories
  patientRepository = PatientRepository(
    service: patientService,
    capabilities: appCapabilities,
  );
  notificationRepository = NotificationRepository(
    service: notificationService,
    localNotificationService: localNotificationService,
    firebasePushService: firebasePushService,
    capabilities: appCapabilities,
    notificationsDao: notificationsDao,
  );
  appointmentRepository = AppointmentRepository(
    service: appointmentService,
    capabilities: appCapabilities,
    draftStorage: clinicalDraftStorage,
    encryptedStorage: patientEncryptedStorage,
    appointmentsDao: appointmentsDao,
    cryptoService: cryptoService,
    preferencesService: preferencesService,
  );
  medicalHistoryRepository = MedicalHistoryRepository(
    service: medicalHistoryService,
    capabilities: appCapabilities,
    encryptedStorage: patientEncryptedStorage,
    medicalDocumentsDao: medicalDocumentsDao,
    cryptoService: cryptoService,
    preferencesService: preferencesService,
  );
  medicalProblemRepository = MedicalProblemRepository(
    service: medicalProblemService,
    capabilities: appCapabilities,
  );
  clinicalEncounterRepository = ClinicalEncounterRepository(
    service: clinicalEncounterService,
    draftStorage: clinicalDraftStorage,
    clinicalDraftsDao: clinicalDraftsDao,
    cryptoService: cryptoService,
    backgroundTaskService: backgroundTaskService,
  );
  authRepository = AuthRepository(
    service: authService,
    tokenStorage: tokenStorage,
  );

  // 5. Auth ViewModel & Session Restoration
  authViewModel = AuthViewModel(
    authRepository: authRepository,
    notificationRepository: notificationRepository,
    policies: appPolicies,
    eventBus: eventBus,
    purgeLocalCache: clearAllRepositoryCaches,
  );
  await authViewModel.restoreSession();

  Future<void> handleLogout() async {
    await authViewModel.logout();
  }

  // 6. Services & Local Notification Initialization with Payload Handler
  await localNotificationService.initialize(
    onDidReceiveNotificationResponse: (response) {
      final payload = response.payload;
      if (payload != null && payload.isNotEmpty) {
        handleNotificationPayload(
          payload,
          appointmentRepository: appointmentRepository,
          notificationRepository: notificationRepository,
          medicalHistoryRepository: medicalHistoryRepository,
          authViewModel: authViewModel,
          appCapabilities: appCapabilities,
        );
      }
    },
  );

  // 7. Firebase Push Service Initialization
  bool firebaseInitialized = false;
  if (appCapabilities.supportsPushNotifications) {
    firebaseInitialized = await firebasePushService.initialize();
  }

  if (firebaseInitialized) {
    void emitPushSync(Map<String, dynamic> data) {
      final appointmentId =
          (data['appointment_id'] ?? data['turno_id'] ?? data['appointmentId'])
              ?.toString();
      final patientId =
          (data['patient_id'] ?? data['paciente_id'] ?? data['patientId'])
              ?.toString();
      eventBus.emit(
        ExternalSyncRequested(
          appointmentId: appointmentId,
          patientId: patientId,
          source: 'fcm',
        ),
      );
    }

    firebasePushService.onMessage.listen((message) {
      final isSilentSync =
          message.data['silent']?.toString() == 'true' ||
          message.data['sync_only']?.toString() == 'true';
      if (isSilentSync) {
        emitPushSync(message.data);
        return;
      }

      unawaited(
        notificationRepository
            .recordPushMessage(message)
            .then((_) => emitPushSync(message.data))
            .catchError((_) => emitPushSync(message.data)),
      );
      final notification = message.notification;
      final title = notification?.title ?? 'Notificación';
      final body = notification?.body ?? 'Tiene una nueva actualización.';
      final payload =
          message.data['appointment_id'] ??
          message.data['turno_id'] ??
          message.data['payload'] ??
          message.data['id'];
      final channelId =
          message.data['channel_id']?.toString() ?? 'turnos_llamados';
      final notificationId = (payload != null)
          ? (payload.hashCode & 0x7FFFFFFF)
          : DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF;

      localNotificationService.showNotification(
        id: notificationId,
        title: title,
        body: body,
        channelId: channelId,
        payload: payload?.toString(),
      );
    });

    firebasePushService.onMessageOpenedApp.listen((message) {
      unawaited(
        notificationRepository
            .recordPushMessage(message)
            .then((_) => emitPushSync(message.data))
            .catchError((_) => emitPushSync(message.data)),
      );
      final payload =
          message.data['appointment_id'] ??
          message.data['turno_id'] ??
          message.data['payload'] ??
          message.data['id'];
      if (payload != null && payload.toString().isNotEmpty) {
        handleNotificationPayload(
          payload.toString(),
          appointmentRepository: appointmentRepository,
          notificationRepository: notificationRepository,
          medicalHistoryRepository: medicalHistoryRepository,
          authViewModel: authViewModel,
          appCapabilities: appCapabilities,
        );
      }
    });

    firebasePushService.onTokenRefresh.listen((newToken) {
      notificationRepository.registerDeviceToken(
        token: newToken,
        device: appCapabilities.pushDevicePlatform,
      );
    });

    final initialFcmMessage = await firebasePushService.getInitialMessage();
    if (initialFcmMessage != null) {
      final fcmPayload =
          initialFcmMessage.data['appointment_id'] ??
          initialFcmMessage.data['turno_id'] ??
          initialFcmMessage.data['payload'] ??
          initialFcmMessage.data['id'];
      if (fcmPayload != null && fcmPayload.toString().isNotEmpty) {
        handleNotificationPayload(
          fcmPayload.toString(),
          appointmentRepository: appointmentRepository,
          notificationRepository: notificationRepository,
          medicalHistoryRepository: medicalHistoryRepository,
          authViewModel: authViewModel,
          appCapabilities: appCapabilities,
        );
      }
    }
  }

  // Check cold start notification launch details
  final launchDetails = await localNotificationService
      .getNotificationAppLaunchDetails();
  final bool launchedByNotification =
      launchDetails?.didNotificationLaunchApp ?? false;
  final String? initialPayload = launchedByNotification
      ? launchDetails?.notificationResponse?.payload
      : null;

  if (firebaseInitialized && authViewModel.isAuthenticated) {
    await notificationRepository.registerDeviceToken(
      device: appCapabilities.pushDevicePlatform,
    );
  }

  appointmentViewModel = AppointmentViewModel(
    repository: appointmentRepository,
    notificationRepository: notificationRepository,
    eventBus: eventBus,
  );
  final adminHomeViewModel = AdminHomeViewModel(
    patientRepository: patientRepository,
    appointmentRepository: appointmentRepository,
    policies: appPolicies,
    capabilities: appCapabilities,
    eventBus: eventBus,
  );
  final adminAppointmentsViewModel = AdminAppointmentsViewModel(
    appointmentRepository: appointmentRepository,
    patientRepository: patientRepository,
    eventBus: eventBus,
  );
  final patientRegistryViewModel = PatientRegistryViewModel(
    patientRepository: patientRepository,
    eventBus: eventBus,
  );
  final doctorDirectoryViewModel = DoctorDirectoryViewModel(
    repository: appointmentRepository,
  );
  final doctorScheduleViewModel = DoctorScheduleViewModel(
    repository: appointmentRepository,
    eventBus: eventBus,
  );
  final healthStaffHomeViewModel = HealthStaffHomeViewModel(
    appointmentRepository: appointmentRepository,
    patientRepository: patientRepository,
    policies: appPolicies,
    capabilities: appCapabilities,
    eventBus: eventBus,
  );
  final clinicalEncounterViewModel = ClinicalEncounterViewModel(
    encounterRepository: clinicalEncounterRepository,
    medicalProblemRepository: medicalProblemRepository,
    eventBus: eventBus,
  );

  runApp(
    ClinicaVitalisApp(
      authViewModel: authViewModel,
      appCapabilities: appCapabilities,
      appPolicies: appPolicies,
      eventBus: eventBus,
      patientRepository: patientRepository,
      notificationRepository: notificationRepository,
      appointmentRepository: appointmentRepository,
      medicalHistoryRepository: medicalHistoryRepository,
      medicalProblemRepository: medicalProblemRepository,
      localNotificationService: localNotificationService,
      firebasePushService: firebasePushService,
      adminHomeViewModel: adminHomeViewModel,
      adminAppointmentsViewModel: adminAppointmentsViewModel,
      patientRegistryViewModel: patientRegistryViewModel,
      doctorDirectoryViewModel: doctorDirectoryViewModel,
      doctorScheduleViewModel: doctorScheduleViewModel,
      appointmentViewModel: appointmentViewModel,
      healthStaffHomeViewModel: healthStaffHomeViewModel,
      clinicalEncounterViewModel: clinicalEncounterViewModel,
      initialPayload: initialPayload,
      onLogout: () => unawaited(handleLogout()),
    ),
  );
}

class ClinicaVitalisApp extends StatelessWidget {
  const ClinicaVitalisApp({
    super.key,
    this.authViewModel,
    this.appCapabilities,
    this.appPolicies = const AppPolicies(),
    this.eventBus,
    this.patientRepository,
    this.notificationRepository,
    this.appointmentRepository,
    this.medicalHistoryRepository,
    this.medicalProblemRepository,
    this.localNotificationService,
    this.firebasePushService,
    this.adminHomeViewModel,
    this.adminAppointmentsViewModel,
    this.patientRegistryViewModel,
    this.doctorDirectoryViewModel,
    this.doctorScheduleViewModel,
    this.healthStaffHomeViewModel,
    this.clinicalEncounterViewModel,
    this.homeViewModel,
    this.appointmentViewModel,
    this.myAppointmentsViewModel,
    this.medicalHistoryViewModel,
    this.settingsViewModel,
    this.initialPayload,
    this.onLogout,
  });

  final AuthViewModel? authViewModel;
  final AppCapabilities? appCapabilities;
  final AppPolicies appPolicies;
  final ClinicalEventBus? eventBus;
  final PatientRepository? patientRepository;
  final NotificationRepository? notificationRepository;
  final AppointmentRepository? appointmentRepository;
  final MedicalHistoryRepository? medicalHistoryRepository;
  final MedicalProblemRepository? medicalProblemRepository;
  final LocalNotificationService? localNotificationService;
  final FirebasePushService? firebasePushService;

  final AdminHomeViewModel? adminHomeViewModel;
  final AdminAppointmentsViewModel? adminAppointmentsViewModel;
  final PatientRegistryViewModel? patientRegistryViewModel;
  final DoctorDirectoryViewModel? doctorDirectoryViewModel;
  final DoctorScheduleViewModel? doctorScheduleViewModel;
  final HealthStaffHomeViewModel? healthStaffHomeViewModel;
  final ClinicalEncounterViewModel? clinicalEncounterViewModel;

  final HomeViewModel? homeViewModel;
  final AppointmentViewModel? appointmentViewModel;
  final MyAppointmentsViewModel? myAppointmentsViewModel;
  final MedicalHistoryViewModel? medicalHistoryViewModel;
  final SettingsViewModel? settingsViewModel;
  final String? initialPayload;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Clínica Vitalis',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _AuthRoot(
        authViewModel: authViewModel,
        appCapabilities: appCapabilities,
        appPolicies: appPolicies,
        eventBus: eventBus,
        patientRepository: patientRepository,
        notificationRepository: notificationRepository,
        appointmentRepository: appointmentRepository,
        medicalHistoryRepository: medicalHistoryRepository,
        medicalProblemRepository: medicalProblemRepository,
        localNotificationService: localNotificationService,
        firebasePushService: firebasePushService,
        adminHomeViewModel: adminHomeViewModel,
        adminAppointmentsViewModel: adminAppointmentsViewModel,
        patientRegistryViewModel: patientRegistryViewModel,
        doctorDirectoryViewModel: doctorDirectoryViewModel,
        doctorScheduleViewModel: doctorScheduleViewModel,
        healthStaffHomeViewModel: healthStaffHomeViewModel,
        clinicalEncounterViewModel: clinicalEncounterViewModel,
        homeViewModel: homeViewModel,
        appointmentViewModel: appointmentViewModel,
        myAppointmentsViewModel: myAppointmentsViewModel,
        medicalHistoryViewModel: medicalHistoryViewModel,
        settingsViewModel: settingsViewModel,
        initialPayload: initialPayload,
        onLogout: onLogout,
      ),
    );
  }
}

class _AuthRoot extends StatefulWidget {
  const _AuthRoot({
    this.authViewModel,
    this.appCapabilities,
    this.appPolicies = const AppPolicies(),
    this.eventBus,
    this.patientRepository,
    this.notificationRepository,
    this.appointmentRepository,
    this.medicalHistoryRepository,
    this.medicalProblemRepository,
    this.localNotificationService,
    this.firebasePushService,
    this.adminHomeViewModel,
    this.adminAppointmentsViewModel,
    this.patientRegistryViewModel,
    this.doctorDirectoryViewModel,
    this.doctorScheduleViewModel,
    this.healthStaffHomeViewModel,
    this.clinicalEncounterViewModel,
    this.homeViewModel,
    this.appointmentViewModel,
    this.myAppointmentsViewModel,
    this.medicalHistoryViewModel,
    this.settingsViewModel,
    this.initialPayload,
    this.onLogout,
  });

  final AuthViewModel? authViewModel;
  final AppCapabilities? appCapabilities;
  final AppPolicies appPolicies;
  final ClinicalEventBus? eventBus;
  final PatientRepository? patientRepository;
  final NotificationRepository? notificationRepository;
  final AppointmentRepository? appointmentRepository;
  final MedicalHistoryRepository? medicalHistoryRepository;
  final MedicalProblemRepository? medicalProblemRepository;
  final LocalNotificationService? localNotificationService;
  final FirebasePushService? firebasePushService;

  final AdminHomeViewModel? adminHomeViewModel;
  final AdminAppointmentsViewModel? adminAppointmentsViewModel;
  final PatientRegistryViewModel? patientRegistryViewModel;
  final DoctorDirectoryViewModel? doctorDirectoryViewModel;
  final DoctorScheduleViewModel? doctorScheduleViewModel;
  final HealthStaffHomeViewModel? healthStaffHomeViewModel;
  final ClinicalEncounterViewModel? clinicalEncounterViewModel;

  final HomeViewModel? homeViewModel;
  final AppointmentViewModel? appointmentViewModel;
  final MyAppointmentsViewModel? myAppointmentsViewModel;
  final MedicalHistoryViewModel? medicalHistoryViewModel;
  final SettingsViewModel? settingsViewModel;
  final String? initialPayload;
  final VoidCallback? onLogout;

  @override
  State<_AuthRoot> createState() => _AuthRootState();
}

class _AuthRootState extends State<_AuthRoot> {
  bool _payloadHandled = false;
  HomeViewModel? _ownedHomeViewModel;
  AppointmentViewModel? _ownedAppointmentViewModel;
  MyAppointmentsViewModel? _ownedMyAppointmentsViewModel;
  MedicalHistoryViewModel? _ownedMedicalHistoryViewModel;
  SettingsViewModel? _ownedSettingsViewModel;
  bool _needsFreshPatientViewModels = false;

  @override
  void initState() {
    super.initState();
    _handleInitialPayloadIfNeeded();
  }

  @override
  void dispose() {
    _disposeOwnedPatientViewModels();
    super.dispose();
  }

  void _disposeOwnedPatientViewModels({bool defer = false}) {
    final homeVm = _ownedHomeViewModel;
    final appointmentVm = _ownedAppointmentViewModel;
    final myAppointmentsVm = _ownedMyAppointmentsViewModel;
    final medicalHistoryVm = _ownedMedicalHistoryViewModel;
    final settingsVm = _ownedSettingsViewModel;

    _ownedHomeViewModel = null;
    _ownedAppointmentViewModel = null;
    _ownedMyAppointmentsViewModel = null;
    _ownedMedicalHistoryViewModel = null;
    _ownedSettingsViewModel = null;

    void disposeAll() {
      homeVm?.dispose();
      appointmentVm?.dispose();
      myAppointmentsVm?.dispose();
      medicalHistoryVm?.dispose();
      settingsVm?.dispose();
    }

    if (!defer) {
      disposeAll();
      return;
    }

    if (homeVm == null &&
        appointmentVm == null &&
        myAppointmentsVm == null &&
        medicalHistoryVm == null &&
        settingsVm == null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      disposeAll();
    });
  }

  Widget _buildPatientHomeScreen() {
    if (_needsFreshPatientViewModels) {
      _needsFreshPatientViewModels = false;
      _disposeOwnedPatientViewModels(defer: true);
    }

    final homeViewModel =
        widget.homeViewModel ??
        (_ownedHomeViewModel ??=
            (widget.patientRepository != null &&
                widget.notificationRepository != null &&
                widget.appointmentRepository != null &&
                widget.medicalHistoryRepository != null &&
                widget.medicalProblemRepository != null)
            ? (HomeViewModel(
                patientRepository: widget.patientRepository!,
                notificationRepository: widget.notificationRepository!,
                appointmentRepository: widget.appointmentRepository!,
                medicalHistoryRepository: widget.medicalHistoryRepository!,
                medicalProblemRepository: widget.medicalProblemRepository!,
                capabilities: widget.appCapabilities,
                policies: widget.appPolicies,
                eventBus: widget.eventBus,
              )..load())
            : null);

    final appointmentViewModel =
        widget.appointmentViewModel ??
        (_ownedAppointmentViewModel ??= widget.appointmentRepository != null
            ? AppointmentViewModel(
                repository: widget.appointmentRepository!,
                notificationRepository: widget.notificationRepository,
                eventBus: widget.eventBus,
              )
            : null);

    final myAppointmentsViewModel =
        widget.myAppointmentsViewModel ??
        (_ownedMyAppointmentsViewModel ??= widget.appointmentRepository != null
            ? MyAppointmentsViewModel(
                repository: widget.appointmentRepository!,
                notificationRepository: widget.notificationRepository,
                eventBus: widget.eventBus,
              )
            : null);

    final medicalHistoryViewModel =
        widget.medicalHistoryViewModel ??
        (_ownedMedicalHistoryViewModel ??=
            widget.medicalHistoryRepository != null
            ? MedicalHistoryViewModel(
                repository: widget.medicalHistoryRepository!,
                eventBus: widget.eventBus,
              )
            : null);

    final settingsViewModel =
        widget.settingsViewModel ??
        (_ownedSettingsViewModel ??= widget.patientRepository != null
            ? SettingsViewModel(
                patientRepository: widget.patientRepository!,
                notificationRepository: widget.notificationRepository,
              )
            : null);

    if (homeViewModel == null ||
        appointmentViewModel == null ||
        myAppointmentsViewModel == null ||
        medicalHistoryViewModel == null ||
        settingsViewModel == null) {
      return const _RolePortalUnavailable(
        message: 'El portal del paciente no está configurado.',
      );
    }

    return HomeScreen(
      viewModel: homeViewModel,
      appointmentViewModel: appointmentViewModel,
      myAppointmentsViewModel: myAppointmentsViewModel,
      medicalHistoryViewModel: medicalHistoryViewModel,
      settingsViewModel: settingsViewModel,
      appCapabilities: widget.appCapabilities,
      appPolicies: widget.appPolicies,
      onLogout: () => unawaited(_performLogout()),
    );
  }

  void _handleInitialPayloadIfNeeded() {
    final payload = widget.initialPayload;
    if (payload != null && payload.isNotEmpty && !_payloadHandled) {
      _payloadHandled = true;
      final authVM = widget.authViewModel;
      if (authVM == null || authVM.isAuthenticated) {
        handleNotificationPayload(
          payload,
          appointmentRepository: widget.appointmentRepository,
          notificationRepository: widget.notificationRepository,
          medicalHistoryRepository: widget.medicalHistoryRepository,
          authViewModel: authVM,
          appCapabilities: widget.appCapabilities,
        );
      }
    }
  }

  Future<void> _performLogout() async {
    _needsFreshPatientViewModels = true;
    if (widget.onLogout != null) {
      widget.onLogout!();
      return;
    }
    widget.patientRepository?.clearCache();
    widget.notificationRepository?.clearCache();
    widget.appointmentRepository?.clearCache();
    widget.medicalHistoryRepository?.clearCache();
    widget.medicalProblemRepository?.clearCache();
    final vm = widget.authViewModel;
    if (vm != null) {
      await vm.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.authViewModel == null) {
      if (widget.homeViewModel != null) {
        return _buildPatientHomeScreen();
      }
      _handleInitialPayloadIfNeeded();
      return const _RolePortalUnavailable(
        message: 'No se puede abrir el portal sin configurar la autenticación.',
      );
    }

    return ListenableBuilder(
      listenable: widget.authViewModel!,
      builder: (context, _) {
        if (!widget.authViewModel!.isAuthenticated) {
          _needsFreshPatientViewModels = true;
          return LoginScreen(viewModel: widget.authViewModel!);
        }

        _handleInitialPayloadIfNeeded();

        final user = widget.authViewModel!.currentUser;
        if (user == null) {
          return LoginScreen(viewModel: widget.authViewModel!);
        }

        switch (user.role) {
          case UserRole.patient:
            return _buildPatientHomeScreen();
          case UserRole.administrative:
            final appointmentViewModel = widget.appointmentViewModel;
            if (widget.adminHomeViewModel == null ||
                widget.patientRegistryViewModel == null ||
                widget.doctorDirectoryViewModel == null ||
                widget.doctorScheduleViewModel == null ||
                appointmentViewModel == null) {
              return const _RolePortalUnavailable(
                message: 'El portal administrativo no está configurado.',
              );
            }
            return AdminHomeScreen(
              viewModel: widget.adminHomeViewModel!,
              adminAppointmentsViewModel: widget.adminAppointmentsViewModel,
              patientRegistryViewModel: widget.patientRegistryViewModel!,
              doctorDirectoryViewModel: widget.doctorDirectoryViewModel!,
              doctorScheduleViewModel: widget.doctorScheduleViewModel!,
              appointmentViewModel: appointmentViewModel,
              appCapabilities: widget.appCapabilities,
              userName: user.name.isNotEmpty ? user.name : user.email,
              onLogout: _performLogout,
            );
          case UserRole.healthStaff:
            if (widget.healthStaffHomeViewModel == null ||
                widget.clinicalEncounterViewModel == null) {
              return const _RolePortalUnavailable(
                message: 'El portal de Personal de Salud no está configurado.',
              );
            }
            return HealthStaffHomeScreen(
              viewModel: widget.healthStaffHomeViewModel!,
              encounterViewModel: widget.clinicalEncounterViewModel!,
              appCapabilities: widget.appCapabilities,
              doctorId: user.profileId ?? user.id,
              doctorName: user.name.isNotEmpty ? user.name : user.email,
              specialty: user.specialty ?? 'Personal de Salud',
              onLogout: _performLogout,
            );
        }
      },
    );
  }
}

class _RolePortalUnavailable extends StatelessWidget {
  const _RolePortalUnavailable({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}
