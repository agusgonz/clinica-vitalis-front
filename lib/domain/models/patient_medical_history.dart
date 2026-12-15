import 'package:flutter/foundation.dart';

import 'clinical_encounter.dart';
import 'medical_problem.dart';

/// Clinical indication / prescription derived from an encounter's SOAP plan.
class ClinicalPrescription {
  const ClinicalPrescription({
    required this.encounterId,
    required this.date,
    required this.practitionerName,
    required this.reasonForVisit,
    required this.planInstructions,
  });

  final String encounterId;
  final DateTime date;
  final String practitionerName;
  final String reasonForVisit;
  final String planInstructions;

  Map<String, dynamic> toJson() => {
    'encounter_id': encounterId,
    'date': date.toIso8601String(),
    'practitioner_name': practitionerName,
    'reason_for_visit': reasonForVisit,
    'plan_instructions': planInstructions,
  };

  factory ClinicalPrescription.fromJson(Map<String, dynamic> json) {
    return ClinicalPrescription(
      encounterId: (json['encounter_id'] ?? json['encounterId'] ?? '')
          .toString(),
      date:
          DateTime.tryParse((json['date'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      practitionerName:
          (json['practitioner_name'] ?? json['practitioner'] ?? '').toString(),
      reasonForVisit: (json['reason_for_visit'] ?? json['reasonForVisit'] ?? '')
          .toString(),
      planInstructions:
          (json['plan_instructions'] ?? json['planInstructions'] ?? '')
              .toString(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ClinicalPrescription &&
        other.encounterId == encounterId &&
        other.date == date &&
        other.practitionerName == practitionerName &&
        other.reasonForVisit == reasonForVisit &&
        other.planInstructions == planInstructions;
  }

  @override
  int get hashCode => Object.hash(
    encounterId,
    date,
    practitionerName,
    reasonForVisit,
    planInstructions,
  );
}

/// Complete read-only medical history returned by `GET /patients/me/medical-history`.
class PatientMedicalHistory {
  const PatientMedicalHistory({
    required this.encounters,
    required this.medicalProblems,
    required this.prescriptions,
  });

  static const PatientMedicalHistory empty = PatientMedicalHistory(
    encounters: [],
    medicalProblems: [],
    prescriptions: [],
  );

  final List<ClinicalEncounter> encounters;
  final List<MedicalProblem> medicalProblems;
  final List<ClinicalPrescription> prescriptions;

  bool get isEmpty =>
      encounters.isEmpty && medicalProblems.isEmpty && prescriptions.isEmpty;

  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toJson() => {
    'encounters': encounters.map((e) => e.toJson()).toList(),
    'medical_problems': medicalProblems.map((p) => p.toJson()).toList(),
    'prescriptions': prescriptions.map((r) => r.toJson()).toList(),
  };

  factory PatientMedicalHistory.fromJson(Map<String, dynamic> json) {
    final rawEncounters = json['encounters'] as List? ?? const [];
    final rawProblems = json['medical_problems'] as List? ?? const [];
    final rawPrescriptions = json['prescriptions'] as List? ?? const [];

    return PatientMedicalHistory(
      encounters: rawEncounters
          .whereType<Map>()
          .map((e) => ClinicalEncounter.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      medicalProblems: rawProblems
          .whereType<Map>()
          .map((p) => MedicalProblem.fromJson(Map<String, dynamic>.from(p)))
          .toList(),
      prescriptions: rawPrescriptions
          .whereType<Map>()
          .map(
            (r) => ClinicalPrescription.fromJson(Map<String, dynamic>.from(r)),
          )
          .toList(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PatientMedicalHistory &&
        listEquals(other.encounters, encounters) &&
        listEquals(other.medicalProblems, medicalProblems) &&
        listEquals(other.prescriptions, prescriptions);
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(encounters),
    Object.hashAll(medicalProblems),
    Object.hashAll(prescriptions),
  );
}
