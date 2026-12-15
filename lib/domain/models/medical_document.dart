enum DocumentType { report, labTest, prescription }

class MedicalDocument {
  const MedicalDocument({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.date,
    required this.buttonLabel,
  });

  final String id;
  final String title;
  final String subtitle;
  final DocumentType type;
  final String date;
  final String buttonLabel;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'type': type.name,
    'date': date,
    'button_label': buttonLabel,
  };

  factory MedicalDocument.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] ?? '').toString();
    final DocumentType type;
    switch (rawType) {
      case 'labTest':
        type = DocumentType.labTest;
        break;
      case 'prescription':
        type = DocumentType.prescription;
        break;
      case 'report':
      default:
        type = DocumentType.report;
        break;
    }

    return MedicalDocument(
      id: (json['id'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      subtitle: (json['subtitle'] ?? '') as String,
      type: type,
      date: (json['date'] ?? '') as String,
      buttonLabel:
          (json['button_label'] ?? json['buttonLabel'] ?? '') as String,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MedicalDocument &&
        other.id == id &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.type == type &&
        other.date == date &&
        other.buttonLabel == buttonLabel;
  }

  @override
  int get hashCode => Object.hash(id, title, subtitle, type, date, buttonLabel);
}
