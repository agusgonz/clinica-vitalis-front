class FormVitals {
  const FormVitals({
    required this.systolicPressure,
    required this.diastolicPressure,
    required this.weight,
    required this.temperature,
  });

  static const int minSystolicBP = 40;
  static const int maxSystolicBP = 300;
  static const int minDiastolicBP = 20;
  static const int maxDiastolicBP = 200;
  static const double minWeight = 0.5;
  static const double maxWeight = 500;
  static const double minTemperature = 30;
  static const double maxTemperature = 45;

  final int systolicPressure;
  final int diastolicPressure;
  final double weight;
  final double temperature;

  /// Validates physiological Swagger ranges and `systolicBP > diastolicBP`.
  String? validate() {
    if (systolicPressure < minSystolicBP ||
        systolicPressure > maxSystolicBP ||
        diastolicPressure < minDiastolicBP ||
        diastolicPressure > maxDiastolicBP) {
      return 'Revisa los valores de presión arterial.';
    }
    if (systolicPressure <= diastolicPressure) {
      return 'La presión sistólica debe ser mayor que la diastólica.';
    }
    if (weight < minWeight || weight > maxWeight) {
      return 'Revisa el peso ingresado.';
    }
    if (temperature < minTemperature || temperature > maxTemperature) {
      return 'Revisa la temperatura ingresada.';
    }
    return null;
  }

  String get bloodPressureFormatted =>
      '$systolicPressure/$diastolicPressure mmHg';
  String get weightFormatted => '$weight kg';
  String get temperatureFormatted => '$temperature °C';

  Map<String, dynamic> toJson() => {
    'systolic_pressure': systolicPressure,
    'diastolic_pressure': diastolicPressure,
    'weight': weight,
    'temperature': temperature,
  };

  factory FormVitals.fromJson(Map<String, dynamic> json) {
    return FormVitals(
      systolicPressure:
          (json['systolic_pressure'] as num?)?.toInt() ??
          (json['systolicBP'] as num?)?.toInt() ??
          0,
      diastolicPressure:
          (json['diastolic_pressure'] as num?)?.toInt() ??
          (json['diastolicBP'] as num?)?.toInt() ??
          0,
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      temperature: (json['temperature'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FormVitals &&
        other.systolicPressure == systolicPressure &&
        other.diastolicPressure == diastolicPressure &&
        other.weight == weight &&
        other.temperature == temperature;
  }

  @override
  int get hashCode =>
      Object.hash(systolicPressure, diastolicPressure, weight, temperature);
}

class FormSoap {
  const FormSoap({
    required this.subjective,
    required this.objective,
    required this.assessment,
    required this.plan,
  });

  final String subjective;
  final String objective;
  final String assessment;
  final String plan;

  bool get hasContent =>
      subjective.trim().isNotEmpty ||
      objective.trim().isNotEmpty ||
      assessment.trim().isNotEmpty ||
      plan.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'subjective': subjective,
    'objective': objective,
    'assessment': assessment,
    'plan': plan,
  };

  factory FormSoap.fromJson(Map<String, dynamic> json) {
    return FormSoap(
      subjective: (json['subjective'] ?? '') as String,
      objective: (json['objective'] ?? '') as String,
      assessment: (json['assessment'] ?? '') as String,
      plan: (json['plan'] ?? '') as String,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FormSoap &&
        other.subjective == subjective &&
        other.objective == objective &&
        other.assessment == assessment &&
        other.plan == plan;
  }

  @override
  int get hashCode => Object.hash(subjective, objective, assessment, plan);
}

class ClinicalEncounter {
  const ClinicalEncounter({
    required this.id,
    required this.doctorName,
    required this.specialty,
    required this.reason,
    required this.date,
    required this.vitals,
    required this.soap,
    this.hasVitals = true,
    this.hasSoap = true,
    this.appointmentId,
    this.patientId,
    this.patientName,
    this.patientDni,
    this.professionalId,
  });

  final String id;
  final String doctorName;
  final String specialty;
  final String reason;
  final DateTime date;
  final FormVitals vitals;
  final FormSoap soap;
  final bool hasVitals;
  final bool hasSoap;
  final String? appointmentId;
  final String? patientId;
  final String? patientName;
  final String? patientDni;
  final String? professionalId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'doctor_name': doctorName,
    'specialty': specialty,
    'reason': reason,
    'date': date.toIso8601String(),
    'vitals': vitals.toJson(),
    'soap': soap.toJson(),
    'has_vitals': hasVitals,
    'has_soap': hasSoap,
    'appointment_id': appointmentId,
    'patient_id': patientId,
    'patient_name': patientName,
    'patient_dni': patientDni,
    'professional_id': professionalId,
  };

  factory ClinicalEncounter.fromJson(Map<String, dynamic> json) {
    final vitalsMap = json['vitals'] is Map
        ? Map<String, dynamic>.from(json['vitals'] as Map)
        : const <String, dynamic>{};
    final soapMap = json['soap'] is Map
        ? Map<String, dynamic>.from(json['soap'] as Map)
        : const <String, dynamic>{};
    final parsedSoap = FormSoap.fromJson(soapMap);

    return ClinicalEncounter(
      id: (json['id'] ?? '').toString(),
      doctorName: (json['doctor_name'] ?? '').toString(),
      specialty: (json['specialty'] ?? '').toString(),
      reason: (json['reason'] ?? '').toString(),
      date:
          DateTime.tryParse((json['date'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      vitals: FormVitals.fromJson(vitalsMap),
      soap: parsedSoap,
      hasVitals: json['has_vitals'] as bool? ?? vitalsMap.isNotEmpty,
      hasSoap: json['has_soap'] as bool? ?? parsedSoap.hasContent,
      appointmentId: json['appointment_id'] as String?,
      patientId: json['patient_id'] as String?,
      patientName: json['patient_name'] as String?,
      patientDni: json['patient_dni'] as String?,
      professionalId: json['professional_id'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ClinicalEncounter &&
        other.id == id &&
        other.doctorName == doctorName &&
        other.specialty == specialty &&
        other.reason == reason &&
        other.date == date &&
        other.vitals == vitals &&
        other.soap == soap &&
        other.hasVitals == hasVitals &&
        other.hasSoap == hasSoap &&
        other.appointmentId == appointmentId &&
        other.patientId == patientId &&
        other.patientName == patientName &&
        other.patientDni == patientDni &&
        other.professionalId == professionalId;
  }

  @override
  int get hashCode => Object.hash(
    id,
    doctorName,
    specialty,
    reason,
    date,
    vitals,
    soap,
    hasVitals,
    hasSoap,
    appointmentId,
    patientId,
    patientName,
    patientDni,
    professionalId,
  );
}

/// Preventive clinical encounter draft persisted across app lifecycle events.
class ClinicalEncounterDraft {
  const ClinicalEncounterDraft({
    required this.appointmentId,
    required this.patientId,
    required this.reason,
    required this.vitals,
    required this.soap,
    required this.updatedAt,
  });

  final String appointmentId;
  final String patientId;
  final String reason;
  final FormVitals vitals;
  final FormSoap soap;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() => {
    'appointment_id': appointmentId,
    'patient_id': patientId,
    'reason': reason,
    'vitals': {
      'systolic_pressure': vitals.systolicPressure,
      'diastolic_pressure': vitals.diastolicPressure,
      'weight': vitals.weight,
      'temperature': vitals.temperature,
    },
    'soap': {
      'subjective': soap.subjective,
      'objective': soap.objective,
      'assessment': soap.assessment,
      'plan': soap.plan,
    },
    'updated_at': updatedAt.toIso8601String(),
  };

  factory ClinicalEncounterDraft.fromJson(Map<String, dynamic> json) {
    final vitals = json['vitals'] as Map<String, dynamic>? ?? {};
    final soap = json['soap'] as Map<String, dynamic>? ?? {};
    return ClinicalEncounterDraft(
      appointmentId: json['appointment_id'] as String? ?? '',
      patientId: json['patient_id'] as String? ?? '',
      reason: json['reason'] as String? ?? '',
      vitals: FormVitals(
        systolicPressure: vitals['systolic_pressure'] as int? ?? 120,
        diastolicPressure: vitals['diastolic_pressure'] as int? ?? 80,
        weight: (vitals['weight'] as num?)?.toDouble() ?? 70.0,
        temperature: (vitals['temperature'] as num?)?.toDouble() ?? 36.5,
      ),
      soap: FormSoap(
        subjective: soap['subjective'] as String? ?? '',
        objective: soap['objective'] as String? ?? '',
        assessment: soap['assessment'] as String? ?? '',
        plan: soap['plan'] as String? ?? '',
      ),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
