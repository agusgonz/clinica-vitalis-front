import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../domain/models/doctor.dart';
import '../../core/enums/loading_status.dart';

class DoctorDirectoryViewModel extends ChangeNotifier {
  DoctorDirectoryViewModel({
    required AppointmentRepository repository,
    Duration requestTimeout = const Duration(seconds: 10),
  }) : _repository = repository,
       _requestTimeout = requestTimeout;

  final AppointmentRepository _repository;
  final Duration _requestTimeout;

  LoadingStatus _status = LoadingStatus.initial;
  LoadingStatus get status => _status;

  LoadingStatus _mutationStatus = LoadingStatus.initial;
  LoadingStatus get mutationStatus => _mutationStatus;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _mutationErrorMessage;
  String? get mutationErrorMessage => _mutationErrorMessage;

  List<Doctor> _doctors = [];
  List<Doctor> get doctors => List.unmodifiable(_doctors);

  List<String> _specialties = [];
  List<String> get specialties => List.unmodifiable(_specialties);

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  String? _selectedSpecialty;
  String? get selectedSpecialty => _selectedSpecialty;

  bool? _activeFilter;
  bool? get activeFilter => _activeFilter;

  int get totalDoctorsCount => _doctors.length;
  int get activeDoctorsCount => _doctors.where((d) => d.isActive).length;
  int get specialtiesCount => _specialties.length;

  List<Doctor> get filteredDoctors {
    return _doctors.where((doctor) {
      if (_activeFilter != null && doctor.isActive != _activeFilter) {
        return false;
      }

      if (_selectedSpecialty != null &&
          _selectedSpecialty!.isNotEmpty &&
          _selectedSpecialty != 'Todas') {
        final target = _selectedSpecialty!.trim().toLowerCase();
        final matchesSpecialty = doctor.allSpecialties.any(
          (s) => s.trim().toLowerCase() == target,
        );
        if (!matchesSpecialty) return false;
      }

      if (_searchQuery.trim().isNotEmpty) {
        final query = _searchQuery.trim().toLowerCase();
        final matchesName = doctor.name.toLowerCase().contains(query);
        final matchesLicense = doctor.medicalLicense.toLowerCase().contains(
          query,
        );
        final matchesBranch = doctor.branch.toLowerCase().contains(query);
        final matchesAnySpecialty = doctor.allSpecialties.any(
          (s) => s.toLowerCase().contains(query),
        );

        if (!matchesName &&
            !matchesLicense &&
            !matchesBranch &&
            !matchesAnySpecialty) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void filterBySpecialty(String? specialty) {
    _selectedSpecialty = (specialty == 'Todas') ? null : specialty;
    notifyListeners();
  }

  void filterByStatus(bool? isActive) {
    _activeFilter = isActive;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedSpecialty = null;
    _activeFilter = null;
    notifyListeners();
  }

  Future<void> load() async {
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      try {
        _specialties = await _repository.getSpecialties().timeout(
          _requestTimeout,
        );
      } catch (_) {
        _specialties = [];
      }

      _doctors = await _repository.getAvailableDoctors().timeout(
        _requestTimeout,
      );

      if (_specialties.isEmpty) {
        _specialties = _doctors
            .expand((d) => d.allSpecialties)
            .toSet()
            .toList();
      }

      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar el directorio médico.';
      _status = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  /// Registers a new practitioner (`POST /practitioners`) and refreshes directory state.
  Future<bool> createPractitioner({
    required String email,
    required String password,
    required String licenseNumber,
    required String firstName,
    required String lastName,
    required List<String> specialties,
    bool isActive = true,
  }) async {
    if (_mutationStatus == LoadingStatus.loading) return false;
    _mutationStatus = LoadingStatus.loading;
    _mutationErrorMessage = null;
    notifyListeners();

    try {
      final created = await _repository
          .createPractitioner(
            email: email,
            password: password,
            licenseNumber: licenseNumber,
            firstName: firstName,
            lastName: lastName,
            specialties: specialties,
            isActive: isActive,
          )
          .timeout(_requestTimeout);

      _doctors = [created, ..._doctors.where((doc) => doc.id != created.id)];
      _mergeSpecialties(created.allSpecialties);
      _mutationStatus = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _mutationErrorMessage = e.message;
      _mutationStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _mutationErrorMessage = 'No se pudo registrar al profesional.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Updates an existing practitioner (`PUT /practitioners/:id`).
  Future<bool> updatePractitioner({
    required String practitionerId,
    String? email,
    String? licenseNumber,
    String? firstName,
    String? lastName,
    List<String>? specialties,
    bool? isActive,
  }) async {
    if (_mutationStatus == LoadingStatus.loading) return false;
    _mutationStatus = LoadingStatus.loading;
    _mutationErrorMessage = null;
    notifyListeners();

    try {
      final updated = await _repository
          .updatePractitioner(
            practitionerId: practitionerId,
            email: email,
            licenseNumber: licenseNumber,
            firstName: firstName,
            lastName: lastName,
            specialties: specialties,
            isActive: isActive,
          )
          .timeout(_requestTimeout);

      final exists = _doctors.any((doc) => doc.id == practitionerId);
      _doctors = exists
          ? _doctors
                .map((doc) => doc.id == practitionerId ? updated : doc)
                .toList()
          : [updated, ..._doctors];
      _mergeSpecialties(updated.allSpecialties);
      _mutationStatus = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _mutationErrorMessage = e.message;
      _mutationStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _mutationErrorMessage = 'No se pudo actualizar al profesional.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  void _mergeSpecialties(Iterable<String> additions) {
    final merged = <String>{..._specialties};
    for (final spec in additions) {
      final clean = spec.trim();
      if (clean.isNotEmpty) merged.add(clean);
    }
    _specialties = merged.toList();
  }
}
