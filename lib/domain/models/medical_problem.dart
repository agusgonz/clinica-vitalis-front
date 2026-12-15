enum MedicalProblemCategory {
  acute,
  chronic,
  history;

  String get apiValue => name;

  String get label {
    switch (this) {
      case MedicalProblemCategory.acute:
        return 'Agudo';
      case MedicalProblemCategory.chronic:
        return 'Crónico';
      case MedicalProblemCategory.history:
        return 'Antecedente';
    }
  }

  static MedicalProblemCategory fromApi(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return switch (normalized) {
      'acute' || 'agudo' => MedicalProblemCategory.acute,
      'chronic' || 'cronico' || 'crónico' => MedicalProblemCategory.chronic,
      'history' || 'antecedente' => MedicalProblemCategory.history,
      _ => MedicalProblemCategory.chronic,
    };
  }
}

class MedicalProblem {
  const MedicalProblem({
    required this.id,
    required this.patientId,
    required this.title,
    required this.category,
    required this.diagnosisDate,
    required this.isActive,
    this.encounterId,
  });

  final String id;
  final String patientId;
  final String title;
  final MedicalProblemCategory category;
  final DateTime diagnosisDate;
  final bool isActive;
  final String? encounterId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'patient_id': patientId,
    'title': title,
    'category': category.apiValue,
    'diagnosis_date': diagnosisDate.toIso8601String(),
    'is_active': isActive,
    'encounter_id': encounterId,
  };

  factory MedicalProblem.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['diagnosis_date'] ?? json['diagnosisDate'] ?? '')
        .toString();
    return MedicalProblem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      patientId: (json['patient_id'] ?? json['patientId'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      category: MedicalProblemCategory.fromApi(json['category']?.toString()),
      diagnosisDate:
          DateTime.tryParse(rawDate) ?? DateTime.fromMillisecondsSinceEpoch(0),
      isActive: json['is_active'] as bool? ?? json['isActive'] as bool? ?? true,
      encounterId: (json['encounter_id'] ?? json['encounterId']) as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MedicalProblem &&
        other.id == id &&
        other.patientId == patientId &&
        other.title == title &&
        other.category == category &&
        other.diagnosisDate == diagnosisDate &&
        other.isActive == isActive &&
        other.encounterId == encounterId;
  }

  @override
  int get hashCode => Object.hash(
    id,
    patientId,
    title,
    category,
    diagnosisDate,
    isActive,
    encounterId,
  );
}
