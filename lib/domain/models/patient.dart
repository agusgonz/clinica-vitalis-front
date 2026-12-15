/// Represents a summarized clinical indicator of a patient's health status.
class HealthMetric {
  /// Creates an immutable [HealthMetric] instance.
  const HealthMetric({
    required this.label,
    required this.value,
    required this.status,
  });

  /// Clinical indicator name (e.g. `'Presión'`, `'Sangre'`).
  final String label;

  /// Recorded indicator value (e.g. `'120/80'`, `'A +'`).
  final String value;

  /// Status or interpretation of the value (e.g. `'Normal'`, `'Verificado'`).
  final String status;

  /// Creates a copy of this metric replacing the specified fields.
  HealthMetric copyWith({String? label, String? value, String? status}) {
    return HealthMetric(
      label: label ?? this.label,
      value: value ?? this.value,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HealthMetric &&
        other.label == label &&
        other.value == value &&
        other.status == status;
  }

  @override
  int get hashCode => Object.hash(label, value, status);
}

/// Immutable domain model representing a patient in the clinic registry.
class Patient {
  /// Creates an immutable [Patient] instance with demographic and profile data.
  const Patient({
    required this.id,
    required this.name,
    required this.dni,
    this.birthDate = '',
    this.sex = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.plan = '',
    this.photoUrl = '',
    this.metrics = const [],
  });

  /// Unique patient identifier in the registry.
  final String id;

  /// Patient's full first and last name.
  final String name;

  /// National Identity Document (DNI).
  final String dni;

  /// Patient's birth date (`'DD/MM/AAAA'` format).
  final String birthDate;

  /// Registered biological sex or gender of the patient.
  final String sex;

  /// Contact phone number.
  final String phone;

  /// Contact email address.
  final String email;

  /// Residential address of the patient.
  final String address;

  /// Health insurance or medical plan.
  final String plan;

  /// Patient profile photo URL.
  final String photoUrl;

  /// List of summarized health metrics associated with the patient.
  final List<HealthMetric> metrics;

  /// Calculates the patient's age in completed years from [birthDate].
  /// Supports `'DD/MM/AAAA'` and `'YYYY-MM-DD'` formats.
  int? ageYears({DateTime? now}) {
    final trimmed = birthDate.trim();
    if (trimmed.isEmpty) return null;

    DateTime? parsed;
    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(trimmed);
    if (isoMatch != null) {
      parsed = DateTime.tryParse(
        '${isoMatch.group(1)}-${isoMatch.group(2)}-${isoMatch.group(3)}',
      );
    } else {
      final dmyMatch = RegExp(
        r'^(\d{1,2})\s*/\s*(\d{1,2})\s*/\s*(\d{4})$',
      ).firstMatch(trimmed);
      if (dmyMatch != null) {
        final day = int.tryParse(dmyMatch.group(1)!);
        final month = int.tryParse(dmyMatch.group(2)!);
        final year = int.tryParse(dmyMatch.group(3)!);
        if (day != null && month != null && year != null) {
          parsed = DateTime(year, month, day);
        }
      }
    }

    if (parsed == null) return null;
    final ref = now ?? DateTime.now();
    var age = ref.year - parsed.year;
    if (ref.month < parsed.month ||
        (ref.month == parsed.month && ref.day < parsed.day)) {
      age--;
    }
    return age >= 0 ? age : null;
  }

  /// Human-readable age label (e.g. `'32 años'`), or `null` if unavailable.
  String? ageLabel({DateTime? now}) {
    final years = ageYears(now: now);
    if (years == null) return null;
    return years == 1 ? '1 año' : '$years años';
  }

  /// Creates an immutable copy of [Patient] with updated fields.
  Patient copyWith({
    String? id,
    String? name,
    String? dni,
    String? birthDate,
    String? sex,
    String? phone,
    String? email,
    String? address,
    String? plan,
    String? photoUrl,
    List<HealthMetric>? metrics,
  }) {
    return Patient(
      id: id ?? this.id,
      name: name ?? this.name,
      dni: dni ?? this.dni,
      birthDate: birthDate ?? this.birthDate,
      sex: sex ?? this.sex,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      plan: plan ?? this.plan,
      photoUrl: photoUrl ?? this.photoUrl,
      metrics: metrics ?? this.metrics,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Patient) return false;
    if (metrics.length != other.metrics.length) return false;
    for (var i = 0; i < metrics.length; i++) {
      if (metrics[i] != other.metrics[i]) return false;
    }
    return other.id == id &&
        other.name == name &&
        other.dni == dni &&
        other.birthDate == birthDate &&
        other.sex == sex &&
        other.phone == phone &&
        other.email == email &&
        other.address == address &&
        other.plan == plan &&
        other.photoUrl == photoUrl;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    dni,
    birthDate,
    sex,
    phone,
    email,
    address,
    plan,
    photoUrl,
    Object.hashAll(metrics),
  );
}
