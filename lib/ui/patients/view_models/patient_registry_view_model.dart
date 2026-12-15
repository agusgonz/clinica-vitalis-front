import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/patient_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';
import '../../core/utils/birth_date_validator.dart';
import '../../core/utils/dni_validator.dart';

/// Administrative ViewModel for searching, filtering, and registering patients.
///
/// Enforces layered architecture by communicating only with [PatientRepository]
/// without depending on UI classes (`BuildContext` or `Widget`).
class PatientRegistryViewModel extends ChangeNotifier {
  /// Creates a [PatientRegistryViewModel] instance with an injected [PatientRepository].
  PatientRegistryViewModel({
    required PatientRepository patientRepository,
    ClinicalEventBus? eventBus,
  }) : _patientRepository = patientRepository,
       _eventBus = eventBus {
    _initSearchPipeline();
  }

  final PatientRepository _patientRepository;
  final ClinicalEventBus? _eventBus;

  final StreamController<String> _searchStreamController =
      StreamController<String>.broadcast();
  StreamSubscription<List<Patient>>? _searchSubscription;
  List<Patient> _searchResults = [];

  void _initSearchPipeline() {
    _searchSubscription = _searchStreamController.stream
        .where((query) => query.length >= 3 || query.isEmpty)
        .distinct()
        .asyncMap((query) async {
          if (query.isEmpty) {
            return await _patientRepository.getPatients();
          }
          return await _patientRepository.searchPatients(query);
        })
        .listen((results) {
          _searchResults = results;
          // Sync backend query results into the local patient directory.
          if (results.isNotEmpty && _searchQuery.length >= 3) {
            final existingIds = _patients.map((p) => p.id).toSet();
            final newPatients = results.where(
              (p) => !existingIds.contains(p.id),
            );
            if (newPatients.isNotEmpty) {
              _patients = [..._patients, ...newPatients];
            }
          }
          notifyListeners();
        }, onError: (_) {});
  }

  LoadingStatus _status = LoadingStatus.initial;

  /// Current reactive loading status of the patient directory.
  LoadingStatus get status => _status;

  List<Patient> _patients = [];

  /// Complete immutable list of patients loaded in the directory.
  List<Patient> get patients => List.unmodifiable(_patients);

  String _searchQuery = '';

  /// Current search query by name, DNI, email, or phone.
  String get searchQuery => _searchQuery;

  String? _selectedPlanFilter;

  /// Selected medical plan filter (`null` matches all plans).
  String? get selectedPlanFilter => _selectedPlanFilter;

  bool _isRegistering = false;

  /// Whether a patient registration operation is currently in progress.
  bool get isRegistering => _isRegistering;

  String? _errorMessage;

  /// Error message if querying or registering in the directory fails.
  String? get errorMessage => _errorMessage;

  String _dniDraft = '';

  /// Current value entered in the DNI field during real-time validation.
  String get dniDraft => _dniDraft;

  String? _dniValidationError;

  /// Real-time validation error message for the entered DNI, or `null` if valid.
  String? get dniValidationError => _dniValidationError;

  /// Whether the current DNI in the form matches Argentine format (numeric, 7-8 digits).
  bool get isDniValid =>
      _dniDraft.trim().isNotEmpty && _dniValidationError == null;

  /// Total count of patients registered in the directory.
  int get totalPatientsCount => _patients.length;

  /// List of unique medical plans present in the directory.
  List<String> get availablePlans {
    final plans = _patients
        .map((p) => p.plan.trim())
        .where((plan) => plan.isNotEmpty)
        .toSet()
        .toList();
    plans.sort();
    return List.unmodifiable(plans);
  }

  /// List of patients reactively filtered by search query and coverage plan.
  List<Patient> get filteredPatients {
    final query = _searchQuery.trim().toLowerCase();
    final cleanQuery = query.replaceAll('.', '').replaceAll(' ', '');

    final baseList =
        (_searchResults.isNotEmpty && _searchQuery.trim().length >= 3)
        ? _searchResults
        : _patients;

    final list = baseList.where((patient) {
      if (_selectedPlanFilter != null &&
          _selectedPlanFilter!.isNotEmpty &&
          _selectedPlanFilter != 'Todos') {
        if (patient.plan.trim().toLowerCase() !=
            _selectedPlanFilter!.trim().toLowerCase()) {
          return false;
        }
      }

      if (query.isNotEmpty) {
        final name = patient.name.toLowerCase();
        final dni = patient.dni.toLowerCase();
        final cleanDni = dni.replaceAll('.', '').replaceAll(' ', '');
        final email = patient.email.toLowerCase();
        final phone = patient.phone.toLowerCase();

        final matchesName = name.contains(query);
        final matchesDni =
            dni.contains(query) ||
            (cleanQuery.isNotEmpty && cleanDni.contains(cleanQuery));
        final matchesEmail = email.contains(query);
        final matchesPhone = phone.contains(query);

        if (!matchesName && !matchesDni && !matchesEmail && !matchesPhone) {
          return false;
        }
      }

      return true;
    }).toList();

    return List.unmodifiable(list);
  }

  /// Updates the patient directory search term.
  void setSearchQuery(String query) {
    _searchQuery = query;
    if (!_searchStreamController.isClosed) {
      _searchStreamController.add(query);
    }
    notifyListeners();
  }

  /// Filters the directory by medical plan or coverage.
  void filterByPlan(String? plan) {
    _selectedPlanFilter = (plan == 'Todos') ? null : plan;
    notifyListeners();
  }

  /// Resets all active search and coverage filters.
  void clearFilters() {
    _searchQuery = '';
    _selectedPlanFilter = null;
    notifyListeners();
  }

  /// Validates Argentine DNI format in real time (numeric, 7-8 digits)
  /// and notifies listeners of the state change.
  String? validateDniInRealTime(String? value) {
    _dniDraft = value ?? '';
    _dniValidationError = DniValidator.validate(value);
    notifyListeners();
    return _dniValidationError;
  }

  /// Resets real-time validation state for the DNI field.
  void resetDniValidation() {
    _dniDraft = '';
    _dniValidationError = null;
    notifyListeners();
  }

  /// Loads the patient directory list from [PatientRepository].
  Future<void> load({bool forceRefresh = false}) async {
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _patients = forceRefresh
          ? await _patientRepository.getPatients(forceRefresh: true)
          : await _patientRepository.getPatients();
      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar el padrón de pacientes.';
      _status = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  /// Updates an existing patient in the directory and refreshes the reactive list.
  ///
  /// Returns `true` if the update succeeded and `false` on error.
  Future<bool> updatePatient({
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
    if (_isRegistering) return false;

    final resolvedName = _resolveNameParts(
      name: name,
      firstName: firstName,
      lastName: lastName,
    );
    final nameError = _validateNameParts(resolvedName);
    if (nameError != null) {
      _errorMessage = nameError;
      notifyListeners();
      return false;
    }

    final dniError = DniValidator.validate(dni);
    if (dniError != null) {
      _dniDraft = dni;
      _dniValidationError = dniError;
      _errorMessage = dniError;
      notifyListeners();
      return false;
    }

    final birthDateError = BirthDateValidator.validate(birthDate);
    if (birthDateError != null) {
      _errorMessage = birthDateError;
      notifyListeners();
      return false;
    }

    _isRegistering = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final updated = await _patientRepository.updatePatient(
        patientId: patientId,
        name: '${resolvedName.firstName} ${resolvedName.lastName}',
        firstName: resolvedName.firstName,
        lastName: resolvedName.lastName,
        dni: dni.trim(),
        birthDate: birthDate.trim(),
        sex: sex.trim(),
        phone: phone.trim(),
        email: email.trim(),
        address: address.trim(),
        plan: plan.trim().isEmpty ? 'Particular' : plan.trim(),
      );
      _patients = _patients
          .map((patient) => patient.id == patientId ? updated : patient)
          .toList();
      _dniDraft = '';
      _dniValidationError = null;
      _eventBus?.emit(PatientRegistered(updated.id));
      _status = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      return false;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      return false;
    } on BadRequestException catch (e) {
      _errorMessage = _formatBadRequestMessage(e);
      return false;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo actualizar el paciente del padrón.';
      return false;
    } finally {
      _isRegistering = false;
      notifyListeners();
    }
  }

  Future<bool> registerPatient({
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
    if (_isRegistering) return false;

    final resolvedName = _resolveNameParts(
      name: name,
      firstName: firstName,
      lastName: lastName,
    );
    final nameError = _validateNameParts(resolvedName);
    if (nameError != null) {
      _errorMessage = nameError;
      notifyListeners();
      return false;
    }

    final dniError = DniValidator.validate(dni);
    if (dniError != null) {
      _dniDraft = dni;
      _dniValidationError = dniError;
      _errorMessage = dniError;
      notifyListeners();
      return false;
    }

    final birthDateError = BirthDateValidator.validate(birthDate);
    if (birthDateError != null) {
      _errorMessage = birthDateError;
      notifyListeners();
      return false;
    }

    _isRegistering = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _patientRepository.registerPatient(
        name: '${resolvedName.firstName} ${resolvedName.lastName}',
        firstName: resolvedName.firstName,
        lastName: resolvedName.lastName,
        dni: dni.trim(),
        birthDate: birthDate.trim(),
        sex: sex.trim(),
        phone: phone.trim(),
        email: email.trim(),
        address: address.trim(),
        plan: plan.trim().isEmpty ? 'Particular' : plan.trim(),
      );

      _patients = [..._patients, created];
      _dniDraft = '';
      _dniValidationError = null;
      _eventBus?.emit(PatientRegistered(created.id));
      _status = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      return false;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      return false;
    } on BadRequestException catch (e) {
      _errorMessage = _formatBadRequestMessage(e);
      return false;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo registrar el paciente en el padrón.';
      return false;
    } finally {
      _isRegistering = false;
      notifyListeners();
    }
  }

  ({String firstName, String lastName}) _resolveNameParts({
    required String name,
    required String firstName,
    required String lastName,
  }) {
    final cleanFirst = firstName.trim();
    final cleanLast = lastName.trim();
    if (cleanFirst.isNotEmpty || cleanLast.isNotEmpty) {
      return (firstName: cleanFirst, lastName: cleanLast);
    }

    final tokens = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .toList();
    if (tokens.isEmpty) {
      return (firstName: '', lastName: '');
    }
    if (tokens.length == 1) {
      return (firstName: tokens.first, lastName: '');
    }
    return (firstName: tokens.first, lastName: tokens.sublist(1).join(' '));
  }

  String? _validateNameParts(({String firstName, String lastName}) parts) {
    if (parts.firstName.length < 2) {
      return 'El nombre debe tener al menos 2 caracteres.';
    }
    if (parts.lastName.length < 2) {
      return 'El apellido es obligatorio y debe tener al menos 2 caracteres.';
    }
    return null;
  }

  String _formatBadRequestMessage(BadRequestException exception) {
    if (exception.errors.isNotEmpty) {
      final details = exception.errors
          .map((item) => item['message']?.toString().trim() ?? '')
          .where((msg) => msg.isNotEmpty)
          .toList();
      if (details.isNotEmpty) {
        return details.join(' ');
      }
    }
    return exception.message;
  }

  @override
  void dispose() {
    _searchSubscription?.cancel();
    _searchSubscription = null;
    _searchStreamController.close();
    super.dispose();
  }
}
