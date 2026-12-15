import 'package:clinica_vitalis_app/data/repositories/appointment_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/auth_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/medical_history_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/medical_problem_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/notification_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/patient_repository.dart';
import 'package:clinica_vitalis_app/data/services/appointment_service.dart';
import 'package:clinica_vitalis_app/data/services/auth_token_storage.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/data/services/firebase_push_service.dart';
import 'package:clinica_vitalis_app/data/services/http_auth_service.dart';
import 'package:clinica_vitalis_app/data/services/local_notification_service.dart';
import 'package:clinica_vitalis_app/data/services/medical_history_service.dart';
import 'package:clinica_vitalis_app/data/services/medical_problem_service.dart';
import 'package:clinica_vitalis_app/data/services/notification_service.dart';
import 'package:clinica_vitalis_app/data/services/patient_service.dart';
import 'package:clinica_vitalis_app/domain/models/app_notification.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/auth_user.dart';
import 'package:clinica_vitalis_app/domain/models/clinical_encounter.dart';
import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:clinica_vitalis_app/domain/models/medical_document.dart';
import 'package:clinica_vitalis_app/domain/models/medical_problem.dart';
import 'package:clinica_vitalis_app/domain/models/patient.dart';
import 'package:clinica_vitalis_app/domain/models/patient_medical_history.dart';
import 'package:mocktail/mocktail.dart';

// --- Service Mocks ---
class MockAuthService extends Mock implements IAuthService {}

class MemoryAuthTokenStorage implements AuthTokenStorage {
  String? token;
  String? refreshToken;
  int deleteCount = 0;

  @override
  Future<String?> readAccessToken() async => token;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> writeTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    token = accessToken;
    if (refreshToken != null) {
      this.refreshToken = refreshToken;
    }
  }

  @override
  Future<void> clearTokens() async {
    token = null;
    refreshToken = null;
    deleteCount++;
  }

  @override
  Future<String?> readToken() async => readAccessToken();

  @override
  Future<void> writeToken(String value) async =>
      writeTokens(accessToken: value);

  @override
  Future<void> deleteToken() async => clearTokens();
}

class MockPatientService extends Mock implements PatientService {}

class MockAppointmentService extends Mock implements AppointmentService {}

class MockMedicalHistoryService extends Mock
    implements IMedicalHistoryService {}

class MockMedicalProblemService extends Mock
    implements IMedicalProblemService {}

class MockNotificationService extends Mock implements INotificationService {}

class MockLocalNotificationService extends Mock
    implements LocalNotificationService {}

class MockFirebasePushService extends Mock implements FirebasePushService {}

class MockClinicalEncounterService extends Mock
    implements ClinicalEncounterService {}

// --- Repository Mocks ---
class MockAuthRepository extends Mock implements AuthRepository {
  MockAuthRepository() {
    when(() => events).thenAnswer((_) => const Stream.empty());
  }
}

class MockPatientRepository extends Mock implements PatientRepository {}

class FakeAppointmentDraft extends Fake implements AppointmentDraft {}

class MockAppointmentRepository extends Mock implements AppointmentRepository {
  MockAppointmentRepository() {
    registerFallbackValue(FakeAppointmentDraft());
    when(() => loadBookingDraft()).thenAnswer((_) async => null);
    when(() => saveBookingDraft(any())).thenAnswer((_) async {});
    when(() => clearBookingDraft()).thenAnswer((_) async {});
    when(() => watchScheduledAppointments())
        .thenAnswer((_) => const Stream.empty());
    when(() => getLastSyncTime()).thenAnswer((_) async => null);
    when(() => getLastSyncFormatted()).thenAnswer((_) async => null);
  }
}

class MockMedicalHistoryRepository extends Mock
    implements MedicalHistoryRepository {
  MockMedicalHistoryRepository() {
    when(() => getLastSyncTime()).thenAnswer((_) async => null);
    when(() => getLastSyncFormatted()).thenAnswer((_) async => null);
  }
}

class MockMedicalProblemRepository extends Mock
    implements MedicalProblemRepository {}

class MockNotificationRepository extends Mock
    implements NotificationRepository {
  MockNotificationRepository() {
    when(() => areNotificationsEnabled()).thenAnswer((_) async => true);
    when(() => cancelAppointmentReminder(any())).thenAnswer((_) async {});
    when(() => requestNotificationPermission()).thenAnswer((_) async => true);
    when(
      () => registerDeviceToken(
        token: any(named: 'token'),
        device: any(named: 'device'),
      ),
    ).thenAnswer((_) async => true);
  }
}

class MockClinicalEncounterRepository extends Mock
    implements ClinicalEncounterRepository {}

// --- Fakes for registerFallbackValue ---
class FakeDoctor extends Fake implements Doctor {}

/// Centralized fixtures for consistent, deterministic testing across layers.
class TestFixtures {
  static const doctor1 = Doctor(
    id: 'doc_1',
    name: 'Dr. Roberto Gómez',
    specialty: 'Cardiología',
    branch: 'Sede Central',
    photoUrl: 'https://example.com/doc1.jpg',
    medicalLicense: 'MN 145892',
    specialties: ['Cardiología'],
  );

  static const doctor2 = Doctor(
    id: 'doc_2',
    name: 'Dra. Laura Paez',
    specialty: 'Medicina General',
    branch: 'Sede Norte',
    photoUrl: 'https://example.com/doc2.jpg',
    medicalLicense: 'MN 158902',
    specialties: ['Medicina General', 'Dermatología'],
  );

  static const metrics = <HealthMetric>[
    HealthMetric(label: 'Presión', value: '120/80', status: 'Normal'),
    HealthMetric(label: 'Sangre', value: 'A +', status: 'Verificado'),
    HealthMetric(label: 'Ritmo Card.', value: '72 BPM', status: 'Óptimo'),
  ];

  static const patient = Patient(
    id: 'pac_123',
    name: 'María González',
    dni: '38.492.102',
    birthDate: '15/04/1994',
    sex: 'Femenino',
    phone: '+54 9 11 4567-8901',
    email: 'maria.gonzalez@email.com',
    address: 'Av. Santa Fe 1234, CABA',
    plan: 'Plan OSDE 310',
    photoUrl: 'https://example.com/patient.jpg',
    metrics: metrics,
  );

  static const upcomingAppointment = Appointment(
    id: 'turno_101',
    doctor: doctor1,
    dateTime: 'Viernes, 21 de Agosto - 10:30 hs',
    office: 'Consultorio 304',
    branch: 'Sede Central',
    status: AppointmentStatus.booked,
    isUpcoming: true,
  );

  static const finishedAppointment = Appointment(
    id: 'turno_100',
    doctor: doctor2,
    dateTime: '10 Jul 2026',
    office: 'Consultorio 102',
    branch: 'Sede Norte',
    status: AppointmentStatus.attended,
    isUpcoming: false,
  );

  static const notifications = <AppNotification>[
    AppNotification(
      id: 'notif_1',
      title: 'Turno Recordatorio',
      message: 'Dr. Roberto Gómez (Cardiología) hoy 10:30 hs.',
      date: 'Hace 10 minutos',
      isRead: false,
      type: NotificationType.appointmentReminder,
    ),
    AppNotification(
      id: 'notif_2',
      title: 'Resultado Disponible',
      message: 'Análisis Clínico de Sangre subido por Laboratorio Central.',
      date: 'Ayer',
      isRead: true,
      type: NotificationType.resultAvailable,
    ),
    AppNotification(
      id: 'notif_3',
      title: 'Aviso General',
      message: 'Horario especial por feriado.',
      date: 'Hace 2 días',
      isRead: false,
      type: NotificationType.general,
    ),
  ];

  static const documents = <MedicalDocument>[
    MedicalDocument(
      id: 'hist_1',
      title: 'Informe de Consulta General',
      subtitle: 'Atendido por Dra. Paez • 10/07/2026',
      type: DocumentType.report,
      date: '10/07/2026',
      buttonLabel: 'Ver',
    ),
    MedicalDocument(
      id: 'hist_2',
      title: 'Análisis Clínico Completo',
      subtitle: 'Laboratorio Central • 14/08/2026',
      type: DocumentType.labTest,
      date: '14/08/2026',
      buttonLabel: 'PDF',
    ),
    MedicalDocument(
      id: 'hist_3',
      title: 'Receta Electrónica Vigente',
      subtitle: 'Enalapril 10mg - Qty: 30 comp.',
      type: DocumentType.prescription,
      date: '20/08/2026',
      buttonLabel: 'QR',
    ),
  ];

  static const authUser = AuthUser(
    id: 'pac_123',
    dni: '38492102',
    name: 'María González',
    email: 'maria.gonzalez@email.com',
    role: UserRole.patient,
    plan: 'Plan OSDE 310',
    photoUrl: 'https://example.com/patient.jpg',
  );

  static final encounter = ClinicalEncounter(
    id: 'enc_001',
    appointmentId: 'turno_100',
    patientId: 'pac_123',
    doctorName: 'Dra. Laura Paez',
    specialty: 'Medicina General',
    reason: 'Control de rutina y seguimiento de hipertensión',
    date: DateTime(2026, 7, 10, 10, 30),
    vitals: const FormVitals(
      systolicPressure: 120,
      diastolicPressure: 80,
      weight: 68.5,
      temperature: 36.5,
    ),
    soap: const FormSoap(
      subjective: 'Paciente asintomática, refiere buen apego al tratamiento antihipertensivo.',
      objective: 'Normotensa, auscultación cardiopulmonar limpia, sin edemas.',
      assessment: 'Hipertensión arterial esencial estadio 1 compensada.',
      plan: 'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
    ),
  );

  static final medicalProblems = <MedicalProblem>[
    MedicalProblem(
      id: 'prob_1',
      patientId: 'pac_123',
      title: 'Hipertensión Arterial Primaria',
      category: MedicalProblemCategory.chronic,
      diagnosisDate: DateTime(2024, 5, 10),
      isActive: true,
      encounterId: 'enc_001',
    ),
    MedicalProblem(
      id: 'prob_2',
      patientId: 'pac_123',
      title: 'Rinitis Alérgica Estacional',
      category: MedicalProblemCategory.acute,
      diagnosisDate: DateTime(2026, 6, 15),
      isActive: true,
      encounterId: 'enc_002',
    ),
    MedicalProblem(
      id: 'prob_3',
      patientId: 'pac_123',
      title: 'Fractura de Clavícula Izquierda',
      category: MedicalProblemCategory.history,
      diagnosisDate: DateTime(2022, 11, 4),
      isActive: false,
    ),
  ];

  static final prescriptions = <ClinicalPrescription>[
    ClinicalPrescription(
      encounterId: 'enc_001',
      date: DateTime(2026, 7, 10, 10, 30),
      practitionerName: 'Dra. Laura Paez',
      reasonForVisit: 'Control de rutina y seguimiento de hipertensión',
      planInstructions: 'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
    ),
  ];

  static final medicalHistory = PatientMedicalHistory(
    encounters: [encounter],
    medicalProblems: medicalProblems,
    prescriptions: prescriptions,
  );
}
