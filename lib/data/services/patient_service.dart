import '../network/exceptions/api_exception.dart';

/// Service contract for querying and updating patient data.
///
/// Decouples the simulated data source (mock) from the implementation
/// connected to the REST API via `Dio`.
abstract interface class IPatientService {
  /// Fetches raw profile data for the authenticated patient.
  Future<Map<String, dynamic>> getProfile();

  /// Updates the patient's demographic and contact data.
  Future<Map<String, dynamic>> updateProfile({
    required Map<String, dynamic> profileData,
  });

  /// Fetches the list of patients registered in the clinic directory.
  Future<List<Map<String, dynamic>>> getPatients({String? search});

  /// Fetches a specific patient by [patientId].
  Future<Map<String, dynamic>> getPatientById({required String patientId});

  /// Registers a new patient in the directory and returns its raw payload.
  Future<Map<String, dynamic>> createPatient({
    required Map<String, dynamic> patientData,
  });

  /// Updates a patient in the directory and returns the updated raw payload.
  Future<Map<String, dynamic>> updatePatient({
    required String patientId,
    required Map<String, dynamic> patientData,
  });
}

/// Stateless implementation of [IPatientService] with simulated data.
class PatientService implements IPatientService {
  /// Creates a stateless [PatientService] instance.
  const PatientService();

  /// Simulated network latency in milliseconds for asynchronous operations.
  static const simulatedDelayMs = 300;

  static const Map<String, dynamic> _defaultProfile = {
    'id': 'pac_123',
    'name': 'María González',
    'dni': '38.492.102',
    'birth_date': '15/04/1994',
    'sex': 'Femenino',
    'phone': '+54 9 11 4567-8901',
    'email': 'maria.gonzalez@email.com',
    'address': 'Av. Santa Fe 1234, CABA',
    'plan': 'Plan OSDE 310',
    'photo_url': 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120&auto=format&fit=crop&q=80',
    'metrics': [
      {'label': 'Presión', 'value': '120/80', 'status': 'Normal'},
      {'label': 'Sangre', 'value': 'A +', 'status': 'Verificado'},
      {'label': 'Ritmo Card.', 'value': '72 BPM', 'status': 'Óptimo'},
    ],
  };

  static const List<Map<String, dynamic>> _defaultPadron = [
    _defaultProfile,
    {
      'id': 'pac_124',
      'name': 'Carlos Rodríguez',
      'dni': '32.104.589',
      'birth_date': '22/09/1986',
      'sex': 'Masculino',
      'phone': '+54 9 11 5544-3322',
      'email': 'carlos.rodriguez@email.com',
      'address': 'Av. Cabildo 2040, CABA',
      'plan': 'Swiss Medical SMG20',
      'photo_url': 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120&auto=format&fit=crop&q=80',
      'metrics': <Map<String, dynamic>>[],
    },
  ];

  @override
  Future<Map<String, dynamic>> getProfile() async {
    await Future<void>.delayed(const Duration(milliseconds: simulatedDelayMs));
    return Map<String, dynamic>.from(_defaultProfile);
  }

  @override
  Future<Map<String, dynamic>> updateProfile({
    required Map<String, dynamic> profileData,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: simulatedDelayMs));
    return {..._defaultProfile, ...profileData};
  }

  @override
  Future<List<Map<String, dynamic>>> getPatients({String? search}) async {
    await Future<void>.delayed(const Duration(milliseconds: simulatedDelayMs));
    final cleanSearch = search?.trim().toLowerCase() ?? '';
    return _defaultPadron
        .where((patient) {
          if (cleanSearch.isEmpty) return true;
          final name = (patient['name'] ?? '').toString().toLowerCase();
          final dni = (patient['dni'] ?? '').toString().toLowerCase();
          return name.contains(cleanSearch) || dni.contains(cleanSearch);
        })
        .map((patient) => Map<String, dynamic>.from(patient))
        .toList();
  }

  @override
  Future<Map<String, dynamic>> getPatientById({
    required String patientId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: simulatedDelayMs));
    final cleanId = patientId.trim();
    for (final patient in _defaultPadron) {
      if (patient['id'] == cleanId) {
        return Map<String, dynamic>.from(patient);
      }
    }
    throw const NotFoundException(message: 'Paciente no encontrado.');
  }

  @override
  Future<Map<String, dynamic>> createPatient({
    required Map<String, dynamic> patientData,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: simulatedDelayMs));
    final firstName = (patientData['firstName'] ?? '').toString().trim();
    final lastName = (patientData['lastName'] ?? '').toString().trim();
    final combinedName = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');
    return {
      'id': patientData['id'] ?? 'pac_${DateTime.now().millisecondsSinceEpoch}',
      'name': (patientData['name'] ?? '').toString().trim().isNotEmpty
          ? patientData['name']
          : combinedName,
      if (firstName.isNotEmpty) 'firstName': firstName,
      if (lastName.isNotEmpty) 'lastName': lastName,
      'dni': patientData['dni'] ?? '',
      'birth_date': patientData['birth_date'] ?? '',
      'sex': patientData['sex'] ?? '',
      'phone': patientData['phone'] ?? '',
      'email': patientData['email'] ?? '',
      'address': patientData['address'] ?? '',
      'plan': patientData['plan'] ?? 'Particular',
      'photo_url': patientData['photo_url'] ?? '',
      'metrics': patientData['metrics'] ?? <Map<String, dynamic>>[],
    };
  }

  @override
  Future<Map<String, dynamic>> updatePatient({
    required String patientId,
    required Map<String, dynamic> patientData,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: simulatedDelayMs));
    return {'id': patientId, ...patientData};
  }
}
