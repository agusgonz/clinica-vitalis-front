import '../../core/platform/app_capabilities.dart';
import '../../domain/models/patient.dart';
import '../services/patient_service.dart';

/// Repository acting as the single source of truth for patient profile and directory data.
class PatientRepository {
  /// Creates a [PatientRepository] instance with its injected service.
  PatientRepository({
    required IPatientService service,
    AppCapabilities? capabilities,
  }) : _service = service,
       _capabilities = capabilities;

  final IPatientService _service;
  final AppCapabilities? _capabilities;
  Patient? _cachedProfile;
  List<Patient>? _cachedPatients;

  /// Fetches the authenticated patient profile from memory cache or the service.
  Future<Patient> getProfile({bool forceRefresh = false}) async {
    final cached = _cachedProfile;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    try {
      final raw = await _service.getProfile();
      final patient = _mapToPatient(raw);

      _cachedProfile = patient;
      return patient;
    } catch (_) {
      if (cached != null) {
        return cached;
      }
      rethrow;
    }
  }

  /// Updates the patient profile when supported by the backing service.
  Future<Patient> updateProfile({
    String? name,
    String? dni,
    String? birthDate,
    String? sex,
    String? phone,
    String? email,
    String? address,
    String? plan,
    String? photoUrl,
  }) async {
    final profileData = <String, dynamic>{
      'name': ?name,
      'dni': ?dni,
      'birth_date': ?birthDate,
      'sex': ?sex,
      'phone': ?phone,
      'email': ?email,
      'address': ?address,
      'plan': ?plan,
      'photo_url': ?photoUrl,
    };

    final rawUpdated = await _service.updateProfile(profileData: profileData);
    final updatedPatient = _mapToPatient(rawUpdated);

    _cachedProfile = updatedPatient;

    if (_cachedPatients != null) {
      _cachedPatients = _cachedPatients!
          .map((p) => p.id == updatedPatient.id ? updatedPatient : p)
          .toList();
    }

    return updatedPatient;
  }

  /// Fetches the clinic patient directory as an unmodifiable list.
  Future<List<Patient>> getPatients({bool forceRefresh = false}) async {
    final cached = _cachedPatients;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return List.unmodifiable(cached);
    }

    try {
      final rawList = await _service.getPatients();
      final patients = rawList.map(_mapToPatient).toList();

      _cachedPatients = patients;
      return List.unmodifiable(patients);
    } catch (_) {
      if (cached != null) {
        return List.unmodifiable(cached);
      }
      rethrow;
    }
  }

  /// Fetches a patient by [patientId] (`GET /patients/:id`).
  Future<Patient> getPatientById(
    String patientId, {
    bool forceRefresh = false,
  }) async {
    final cleanId = patientId.trim();
    final cached = _cachedPatients;
    if (!forceRefresh && cached != null) {
      final hit = cached.where((p) => p.id == cleanId).firstOrNull;
      if (hit != null) return hit;
    }
    final raw = await _service.getPatientById(patientId: cleanId);
    final patient = _mapToPatient(raw);
    if (cached != null) {
      final exists = cached.any((p) => p.id == patient.id);
      _cachedPatients = exists
          ? cached.map((p) => p.id == patient.id ? patient : p).toList()
          : [...cached, patient];
    }
    return patient;
  }

  /// Searches patients in the directory via `GET /patients?search=...`,
  /// falling back to the cached/local list when offline.
  Future<List<Patient>> searchPatients(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return await getPatients();

    final isOffline =
        _capabilities != null &&
        !await _capabilities.isNetworkConnectivityAvailable;
    if (!isOffline) {
      try {
        final rawList = await _service.getPatients(search: cleanQuery);
        return rawList.map(_mapToPatient).toList();
      } catch (_) {
        // Fallback to local filtering when offline or mocked without search arg.
      }
    }

    final normalized = cleanQuery.toLowerCase();
    final all = await getPatients();
    return all.where((patient) {
      final matchesName = patient.name.toLowerCase().contains(normalized);
      final matchesDni = patient.dni.toLowerCase().contains(normalized);
      final matchesEmail = patient.email.toLowerCase().contains(normalized);
      final matchesPhone = patient.phone.toLowerCase().contains(normalized);
      return matchesName || matchesDni || matchesEmail || matchesPhone;
    }).toList();
  }

  /// Registers a new patient in the directory and updates memory cache.
  Future<Patient> registerPatient({
    String name = '',
    String firstName = '',
    String lastName = '',
    required String dni,
    required String birthDate,
    required String sex,
    required String phone,
    required String email,
    String address = '',
    String plan = 'Particular',
  }) async {
    final cleanFirstName = firstName.trim();
    final cleanLastName = lastName.trim();
    final resolvedName = name.trim().isNotEmpty
        ? name.trim()
        : [
            cleanFirstName,
            cleanLastName,
          ].where((part) => part.isNotEmpty).join(' ');

    final rawCreated = await _service.createPatient(
      patientData: {
        'name': resolvedName,
        if (cleanFirstName.isNotEmpty) 'firstName': cleanFirstName,
        if (cleanLastName.isNotEmpty) 'lastName': cleanLastName,
        'dni': dni,
        'birth_date': birthDate,
        'sex': sex,
        'phone': phone,
        'email': email,
        'address': address,
        'plan': plan,
      },
    );

    final newPatient = _mapToPatient(rawCreated);

    if (_cachedPatients != null) {
      _cachedPatients = [..._cachedPatients!, newPatient];
    }

    return newPatient;
  }

  /// Updates a patient's directory data and synchronizes caches.
  Future<Patient> updatePatient({
    required String patientId,
    String name = '',
    String firstName = '',
    String lastName = '',
    required String dni,
    required String birthDate,
    required String sex,
    required String phone,
    required String email,
    String address = '',
    String plan = 'Particular',
  }) async {
    final cleanFirstName = firstName.trim();
    final cleanLastName = lastName.trim();
    final resolvedName = name.trim().isNotEmpty
        ? name.trim()
        : [
            cleanFirstName,
            cleanLastName,
          ].where((part) => part.isNotEmpty).join(' ');

    final rawUpdated = await _service.updatePatient(
      patientId: patientId,
      patientData: {
        'name': resolvedName,
        if (cleanFirstName.isNotEmpty) 'firstName': cleanFirstName,
        if (cleanLastName.isNotEmpty) 'lastName': cleanLastName,
        'dni': dni,
        'birth_date': birthDate,
        'sex': sex,
        'phone': phone,
        'email': email,
        'address': address,
        'plan': plan,
      },
    );
    final updatedPatient = _mapToPatient(rawUpdated);
    final cachedPatients = _cachedPatients;
    if (cachedPatients != null) {
      _cachedPatients = cachedPatients
          .map((patient) => patient.id == patientId ? updatedPatient : patient)
          .toList();
    }
    if (_cachedProfile?.id == patientId) _cachedProfile = updatedPatient;
    return updatedPatient;
  }

  /// Clears all cached patient data.
  void clearCache() {
    _cachedProfile = null;
    _cachedPatients = null;
  }

  Patient _mapToPatient(Map<String, dynamic> raw) {
    final rawMetrics = raw['metrics'] as List<dynamic>? ?? const [];
    final metricsList = rawMetrics.whereType<Map>().map((m) {
      final map = Map<String, dynamic>.from(m);
      return HealthMetric(
        label: map['label']?.toString() ?? '',
        value: map['value']?.toString() ?? '',
        status: map['status']?.toString() ?? '',
      );
    }).toList();

    final firstName = (raw['firstName'] ?? raw['nombre'] ?? '')
        .toString()
        .trim();
    final lastName = (raw['lastName'] ?? raw['apellido'] ?? '')
        .toString()
        .trim();
    final combinedName = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');
    final resolvedName = combinedName.isNotEmpty
        ? combinedName
        : (raw['name'] ?? '').toString();

    final rawBirthDate =
        (raw['birthDate'] ?? raw['birth_date'] ?? raw['fechaNacimiento'] ?? '')
            .toString();
    final formattedBirthDate = _formatBirthDate(rawBirthDate);

    final rawSex = (raw['gender'] ?? raw['sex'] ?? raw['sexo'] ?? '')
        .toString();
    final resolvedSex = switch (rawSex) {
      'M' => 'Masculino',
      'F' => 'Femenino',
      'OTHER' || 'OTRO' => 'Otro',
      'X' => 'No binario',
      _ => rawSex,
    };

    return Patient(
      id: (raw['_id'] ?? raw['id'] ?? raw['profileId'] ?? raw['perfilId'] ?? '')
          .toString(),
      name: resolvedName,
      dni: (raw['dni'] ?? '').toString(),
      birthDate: formattedBirthDate,
      sex: resolvedSex,
      phone: (raw['phone'] ?? raw['telefono'] ?? '').toString(),
      email: (raw['email'] ?? '').toString(),
      address: (raw['address'] ?? raw['direccion'] ?? '').toString(),
      plan: (raw['plan'] ?? '').toString(),
      photoUrl: (raw['photo_url'] ?? '').toString(),
      metrics: List.unmodifiable(metricsList),
    );
  }

  String _formatBirthDate(String rawDate) {
    if (rawDate.isEmpty) return '';
    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(rawDate);
    if (isoMatch != null) {
      return '${isoMatch.group(3)}/${isoMatch.group(2)}/${isoMatch.group(1)}';
    }
    return rawDate;
  }
}
