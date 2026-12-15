/// Service contract for clinical history records and encounters.
abstract interface class IMedicalHistoryService {
  /// Returns raw clinical history records (encounters and prescriptions).
  Future<List<Map<String, dynamic>>> getRecords();

  /// Returns the complete medical history payload from `/patients/me/medical-history`.
  Future<Map<String, dynamic>> getMedicalHistory();

  /// Returns the latest clinical encounter payload, or `null` if none exists.
  Future<Map<String, dynamic>?> getLatestEncounter();
}

/// Stateless in-memory mock implementation of [IMedicalHistoryService].
class MedicalHistoryService implements IMedicalHistoryService {
  const MedicalHistoryService();

  @override
  Future<List<Map<String, dynamic>>> getRecords() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return [
      {
        'record_type': 'encounter',
        '_id': 'enc_001',
        'patientId': 'pac_123',
        'appointmentId': 'turno_100',
        'practitionerId': {
          '_id': 'doc_2',
          'firstName': 'Dra. Laura',
          'lastName': 'Paez',
          'specialties': ['Medicina General'],
        },
        'reasonForVisit': 'Control de rutina y seguimiento de hipertensión',
        'date': '2026-07-10T10:30:00.000Z',
        'vitals': {
          'systolicBP': 120,
          'diastolicBP': 80,
          'weight': 68.5,
          'temperature': 36.5,
        },
        'soap': {
          'subjective': 'Paciente asintomática, refiere buen apego al tratamiento antihipertensivo.',
          'objective':
              'Normotensa, auscultación cardiopulmonar limpia, sin edemas.',
          'assessment': 'Hipertensión arterial esencial estadio 1 compensada.',
          'plan': 'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
        },
      },
      {
        'record_type': 'prescription',
        'encounterId': 'enc_001',
        'date': '2026-07-10T10:30:00.000Z',
        'practitioner': 'Dra. Laura Paez',
        'reasonForVisit': 'Control de rutina y seguimiento de hipertensión',
        'planInstructions': 'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
      },
    ];
  }

  @override
  Future<Map<String, dynamic>> getMedicalHistory() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return {
      'encounters': [
        {
          '_id': 'enc_001',
          'patientId': 'pac_123',
          'appointmentId': 'turno_100',
          'practitionerId': {
            '_id': 'doc_2',
            'firstName': 'Dra. Laura',
            'lastName': 'Paez',
            'specialties': ['Medicina General'],
          },
          'reasonForVisit': 'Control de rutina y seguimiento de hipertensión',
          'date': '2026-07-10T10:30:00.000Z',
          'vitals': {
            'systolicBP': 120,
            'diastolicBP': 80,
            'weight': 68.5,
            'temperature': 36.5,
          },
          'soap': {
            'subjective': 'Paciente asintomática, refiere buen apego al tratamiento antihipertensivo.',
            'objective':
                'Normotensa, auscultación cardiopulmonar limpia, sin edemas.',
            'assessment':
                'Hipertensión arterial esencial estadio 1 compensada.',
            'plan': 'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
          },
        },
      ],
      'medicalProblems': [
        {
          '_id': 'prob_1',
          'patientId': 'pac_123',
          'title': 'Hipertensión Arterial Primaria',
          'category': 'chronic',
          'diagnosisDate': '2024-05-10T00:00:00.000Z',
          'isActive': true,
          'encounterId': 'enc_001',
        },
      ],
      'prescriptions': [
        {
          'encounterId': 'enc_001',
          'date': '2026-07-10T10:30:00.000Z',
          'practitioner': 'Dra. Laura Paez',
          'reasonForVisit': 'Control de rutina y seguimiento de hipertensión',
          'planInstructions': 'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>?> getLatestEncounter() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return {
      'id': 'enc_001',
      'patient_id': 'pac_123',
      'appointment_id': 'turno_100',
      'doctor_name': 'Dra. Laura Paez',
      'specialty': 'Medicina General',
      'reason': 'Control de rutina y seguimiento de hipertensión',
      'date': '2026-07-10T10:30:00.000Z',
      'vitals': {
        'systolic_pressure': 120,
        'diastolic_pressure': 80,
        'weight': 68.5,
        'temperature': 36.5,
      },
      'soap': {
        'subjective': 'Paciente asintomática, refiere buen apego al tratamiento antihipertensivo.',
        'objective':
            'Normotensa, auscultación cardiopulmonar limpia, sin edemas.',
        'assessment': 'Hipertensión arterial esencial estadio 1 compensada.',
        'plan': 'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
      },
    };
  }
}
