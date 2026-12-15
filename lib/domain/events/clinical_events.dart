sealed class ClinicalEvent {
  const ClinicalEvent();
}

/// Event emitted when a medical appointment is booked.
final class AppointmentBooked extends ClinicalEvent {
  const AppointmentBooked(this.appointmentId);

  final String appointmentId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppointmentBooked &&
          runtimeType == other.runtimeType &&
          appointmentId == other.appointmentId;

  @override
  int get hashCode => appointmentId.hashCode;
}

/// Event emitted when a medical appointment is cancelled.
final class AppointmentCancelled extends ClinicalEvent {
  const AppointmentCancelled(this.appointmentId);

  final String appointmentId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppointmentCancelled &&
          runtimeType == other.runtimeType &&
          appointmentId == other.appointmentId;

  @override
  int get hashCode => appointmentId.hashCode;
}

/// Event emitted when the user session expires (HTTP 401/403).
final class SessionExpired extends ClinicalEvent {
  const SessionExpired();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionExpired && runtimeType == other.runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// Event emitted when a new patient is registered.
final class PatientRegistered extends ClinicalEvent {
  const PatientRegistered(this.patientId);

  final String patientId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PatientRegistered &&
          runtimeType == other.runtimeType &&
          patientId == other.patientId;

  @override
  int get hashCode => patientId.hashCode;
}

/// Event emitted when a patient's medical record is updated.
final class MedicalRecordUpdated extends ClinicalEvent {
  const MedicalRecordUpdated(this.patientId);

  final String patientId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MedicalRecordUpdated &&
          runtimeType == other.runtimeType &&
          patientId == other.patientId;

  @override
  int get hashCode => patientId.hashCode;
}

/// Event emitted when a healthcare professional saves a clinical encounter (SOAP).
final class ClinicalEncounterCreated extends ClinicalEvent {
  const ClinicalEncounterCreated({
    required this.encounterId,
    required this.patientId,
  });

  final String encounterId;
  final String patientId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClinicalEncounterCreated &&
          runtimeType == other.runtimeType &&
          encounterId == other.encounterId &&
          patientId == other.patientId;

  @override
  int get hashCode => Object.hash(encounterId, patientId);
}

/// Event emitted when a doctor's weekly schedule is updated.
final class DoctorScheduleUpdated extends ClinicalEvent {
  const DoctorScheduleUpdated(this.doctorId);

  final String doctorId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DoctorScheduleUpdated &&
          runtimeType == other.runtimeType &&
          doctorId == other.doctorId;

  @override
  int get hashCode => doctorId.hashCode;
}

/// Event emitted when an external update (e.g. FCM push or remote mutation)
/// requires refreshing cached clinical and appointment data.
final class ExternalSyncRequested extends ClinicalEvent {
  const ExternalSyncRequested({
    this.appointmentId,
    this.patientId,
    this.source = 'push',
  });

  final String? appointmentId;
  final String? patientId;
  final String source;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExternalSyncRequested &&
          runtimeType == other.runtimeType &&
          appointmentId == other.appointmentId &&
          patientId == other.patientId &&
          source == other.source;

  @override
  int get hashCode => Object.hash(appointmentId, patientId, source);
}
