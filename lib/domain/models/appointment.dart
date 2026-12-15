import '../../core/time/clock.dart';
import 'doctor.dart';

enum AppointmentStatus {
  booked,
  cancelled,
  attended;

  String get label => switch (this) {
    AppointmentStatus.booked => 'Reservado',
    AppointmentStatus.cancelled => 'Cancelado',
    AppointmentStatus.attended => 'Atendido',
  };
}

class Appointment {
  const Appointment({
    required this.id,
    required this.doctor,
    required this.dateTime,
    required this.office,
    required this.branch,
    required this.status,
    this.patientId = 'pac_123',
    this.reason = 'Consulta Médica',
    this.isUpcoming = false,
  });

  final String id;
  final Doctor doctor;
  final String patientId;
  final String dateTime;
  final String office;
  final String branch;
  final String reason;
  final AppointmentStatus status;
  final bool isUpcoming;

  /// Parses [dateTime] string into a [DateTime] object.
  DateTime? get scheduledDateTime {
    if (dateTime.isEmpty) return null;

    final isoParsed = DateTime.tryParse(dateTime);
    if (isoParsed != null) return isoParsed;

    try {
      if (dateTime.contains('-')) {
        final parts = dateTime.split('-');
        final datePart = parts[0].trim();
        final timePart = parts.length > 1
            ? parts[1].trim().replaceAll(RegExp(r'(HS|hs|h|H)'), '').trim()
            : '00:00';

        final dateSubParts = datePart.split('/').map((e) => e.trim()).toList();
        if (dateSubParts.length == 3) {
          final day = int.parse(dateSubParts[0]);
          final month = int.parse(dateSubParts[1]);
          final year = int.parse(dateSubParts[2]);

          final timeSubParts = timePart
              .split(':')
              .map((e) => e.trim())
              .toList();
          final hour = timeSubParts.isNotEmpty
              ? int.tryParse(timeSubParts[0]) ?? 0
              : 0;
          final minute = timeSubParts.length > 1
              ? int.tryParse(timeSubParts[1]) ?? 0
              : 0;

          return DateTime(year, month, day, hour, minute);
        }
      }
    } catch (_) {}

    return null;
  }

  /// Validates whether the appointment date/time is strictly in the future.
  bool isFutureAppointment({Clock clock = Clock.system}) {
    final dt = scheduledDateTime;
    if (dt == null) return false;
    return dt.isAfter(clock.now());
  }

  /// Calculates the reminder date (24 hours before appointment), with strict temporal validation.
  DateTime? get reminderDate {
    final dt = scheduledDateTime;
    if (dt == null) return null;
    return dt.subtract(const Duration(hours: 24));
  }

  /// Validates whether the reminder date is valid and in the future.
  bool hasValidFutureReminder({Clock clock = Clock.system}) {
    final rd = reminderDate;
    if (rd == null) return false;
    return rd.isAfter(clock.now());
  }

  Appointment copyWith({
    String? id,
    Doctor? doctor,
    String? patientId,
    String? dateTime,
    String? office,
    String? branch,
    String? reason,
    AppointmentStatus? status,
    bool? isUpcoming,
  }) {
    return Appointment(
      id: id ?? this.id,
      doctor: doctor ?? this.doctor,
      patientId: patientId ?? this.patientId,
      dateTime: dateTime ?? this.dateTime,
      office: office ?? this.office,
      branch: branch ?? this.branch,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      isUpcoming: isUpcoming ?? this.isUpcoming,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Appointment &&
        other.id == id &&
        other.doctor == doctor &&
        other.patientId == patientId &&
        other.dateTime == dateTime &&
        other.office == office &&
        other.branch == branch &&
        other.reason == reason &&
        other.status == status &&
        other.isUpcoming == isUpcoming;
  }

  @override
  int get hashCode => Object.hash(
    id,
    doctor,
    patientId,
    dateTime,
    office,
    branch,
    reason,
    status,
    isUpcoming,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'doctor': doctor.toJson(),
    'patient_id': patientId,
    'date_time': dateTime,
    'office': office,
    'branch': branch,
    'reason': reason,
    'status': status.name,
    'is_upcoming': isUpcoming,
  };

  factory Appointment.fromJson(Map<String, dynamic> json) {
    final doctorMap = json['doctor'] is Map<String, dynamic>
        ? json['doctor'] as Map<String, dynamic>
        : <String, dynamic>{};
    final doctor = Doctor.fromJson(doctorMap);

    final rawStatus = (json['status'] ?? json['estado'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final AppointmentStatus status;
    switch (rawStatus) {
      case 'booked':
      case 'confirmed':
      case 'confirmada':
      case 'confirmado':
      case 'reservada':
      case 'reservado':
        status = AppointmentStatus.booked;
        break;
      case 'attended':
      case 'finished':
      case 'finalizada':
      case 'finalizado':
      case 'completada':
      case 'atendida':
      case 'atendido':
        status = AppointmentStatus.attended;
        break;
      case 'cancelled':
      case 'cancelada':
      case 'cancelado':
      default:
        status = AppointmentStatus.cancelled;
        break;
    }

    final isUpcoming =
        json['is_upcoming'] ??
        json['proxima'] ??
        (status == AppointmentStatus.booked);
    final parsedIsUpcoming = isUpcoming is bool
        ? isUpcoming
        : (status == AppointmentStatus.booked);

    return Appointment(
      id: (json['id'] ?? '') as String,
      doctor: doctor,
      patientId:
          (json['patient_id'] ?? json['patientId'] ?? json['paciente_id'] ?? '')
              as String,
      dateTime:
          (json['date_time'] ?? json['dateTime'] ?? json['fecha_hora'] ?? '')
              as String,
      office: (json['office'] ?? json['consultorio'] ?? '') as String,
      branch: (json['branch'] ?? json['sede'] ?? '') as String,
      reason: (json['reason'] ?? json['motivo'] ?? '') as String,
      status: status,
      isUpcoming: parsedIsUpcoming,
    );
  }
}

/// In-progress appointment booking draft persisted across app lifecycle events.
class AppointmentDraft {
  const AppointmentDraft({
    this.doctorId,
    this.specialty,
    this.selectedDate,
    this.selectedTime,
    this.reason,
  });

  final String? doctorId;
  final String? specialty;
  final String? selectedDate;
  final String? selectedTime;
  final String? reason;

  Map<String, dynamic> toJson() => {
    'doctor_id': doctorId,
    'specialty': specialty,
    'selected_date': selectedDate,
    'selected_time': selectedTime,
    'reason': reason,
  };

  factory AppointmentDraft.fromJson(Map<String, dynamic> json) =>
      AppointmentDraft(
        doctorId: json['doctor_id'] as String?,
        specialty: json['specialty'] as String?,
        selectedDate: json['selected_date'] as String?,
        selectedTime: json['selected_time'] as String?,
        reason: json['reason'] as String?,
      );
}
