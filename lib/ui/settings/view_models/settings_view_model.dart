import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/repositories/patient_repository.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';
import '../../core/utils/dni_validator.dart';

/// ViewModel managing reactive patient profile state and session settings.
///
/// Follows layered architecture by communicating exclusively with [PatientRepository]
/// without any UI dependencies (`BuildContext` or `Widget`).
class SettingsViewModel extends ChangeNotifier {
  /// Creates a [SettingsViewModel] instance with its injected repository.
  SettingsViewModel({
    required PatientRepository patientRepository,
    NotificationRepository? notificationRepository,
  }) : _patientRepository = patientRepository,
       _notificationRepository = notificationRepository;

  final PatientRepository _patientRepository;
  final NotificationRepository? _notificationRepository;

  /// Neutral fallback full name when the profile is not yet available.
  static const defaultName = 'Paciente';

  /// Neutral fallback DNI when the profile is not yet available.
  static const defaultDni = 'Sin DNI';

  /// Neutral fallback birth date when the profile is not yet available.
  static const defaultBirthDate = 'Sin fecha';

  /// Neutral fallback sex when the profile is not yet available.
  static const defaultSex = 'Sin especificar';

  /// Neutral fallback phone number when the profile is not yet available.
  static const defaultPhone = 'Sin teléfono';

  /// Neutral fallback email address when the profile is not yet available.
  static const defaultEmail = 'Sin correo';

  /// Neutral fallback residential address when the profile is not yet available.
  static const defaultAddress = 'Sin domicilio';

  /// Neutral fallback medical plan when the profile is not yet available.
  static const defaultPlan = 'Sin plan';

  /// Neutral fallback avatar URL (empty triggers the default avatar icon).
  static const defaultPhotoUrl = '';

  LoadingStatus _status = LoadingStatus.loading;

  /// Current reactive loading status of the view.
  LoadingStatus get status => _status;

  Patient? _patient;

  /// Currently loaded immutable patient entity.
  Patient? get patient => _patient;

  String? _errorMessage;

  /// Descriptive message if loading or updating the profile fails.
  String? get errorMessage => _errorMessage;

  String? _dniValidationError;

  /// Real-time validation error message for Argentine DNI format.
  String? get dniValidationError => _dniValidationError;

  /// Validates in real time that the entered DNI matches Argentine format (numeric, 7-8 digits).
  String? validateDniInRealTime(String? value) {
    _dniValidationError = DniValidator.validate(value);
    notifyListeners();
    return _dniValidationError;
  }

  /// Returns `true` if a DNI value matches the valid Argentine format.
  bool isDniValid(String? value) => DniValidator.isValid(value);

  bool _isSaving = false;

  /// Whether a profile update operation is currently in progress.
  bool get isSaving => _isSaving;

  /// Whether the profile is currently loading.
  bool get isLoading => _status == LoadingStatus.loading;

  /// Whether the last operation ended with an error status.
  bool get hasError => _status == LoadingStatus.error;

  /// Patient's full name ready for display.
  String get displayName =>
      (_patient?.name.isNotEmpty ?? false) ? _patient!.name : defaultName;

  /// Patient's DNI ready for display.
  String get displayDni =>
      (_patient?.dni.isNotEmpty ?? false) ? _patient!.dni : defaultDni;

  /// Patient's birth date ready for display.
  String get displayBirthDate => (_patient?.birthDate.isNotEmpty ?? false)
      ? _patient!.birthDate
      : defaultBirthDate;

  /// Patient's sex ready for display.
  String get displaySex =>
      (_patient?.sex.isNotEmpty ?? false) ? _patient!.sex : defaultSex;

  /// Patient's contact phone ready for display.
  String get displayPhone =>
      (_patient?.phone.isNotEmpty ?? false) ? _patient!.phone : defaultPhone;

  /// Patient's email address ready for display.
  String get displayEmail =>
      (_patient?.email.isNotEmpty ?? false) ? _patient!.email : defaultEmail;

  /// Patient's residential address ready for display.
  String get displayAddress => (_patient?.address.isNotEmpty ?? false)
      ? _patient!.address
      : defaultAddress;

  /// Patient's health plan ready for display.
  String get displayPlan =>
      (_patient?.plan.isNotEmpty ?? false) ? _patient!.plan : defaultPlan;

  /// Patient's profile photo URL ready for display.
  String get displayPhotoUrl => (_patient?.photoUrl.isNotEmpty ?? false)
      ? _patient!.photoUrl
      : defaultPhotoUrl;

  /// Loads patient profile data from [PatientRepository].
  Future<void> load({bool forceRefresh = false}) async {
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _patient = forceRefresh
          ? await _patientRepository.getProfile(forceRefresh: true)
          : await _patientRepository.getProfile();
      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudieron cargar los datos del perfil.';
      _status = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  /// Updates the patient's demographic and contact data.
  ///
  /// Returns `true` if the update succeeded and `false` on error.
  Future<bool> updateProfile({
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
    if (_isSaving) return false;

    if (dni != null) {
      final dniError = DniValidator.validate(dni);
      if (dniError != null) {
        _dniValidationError = dniError;
        _errorMessage = dniError;
        notifyListeners();
        return false;
      }
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _patient = await _patientRepository.updateProfile(
        name: name,
        dni: dni,
        birthDate: birthDate,
        sex: sex,
        phone: phone,
        email: email,
        address: address,
        plan: plan,
        photoUrl: photoUrl,
      );
      _dniValidationError = null;
      _status = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      return false;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudieron actualizar los datos del paciente.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  bool _notificationsEnabled = false;

  /// Whether notifications are enabled by the user.
  bool get notificationsEnabled => _notificationsEnabled;

  /// Requests contextual notification permissions through [NotificationRepository].
  Future<bool> requestNotificationPermissions() async {
    final notificationRepositoryInstance = _notificationRepository;
    if (notificationRepositoryInstance == null) {
      _notificationsEnabled = true;
      notifyListeners();
      return true;
    }
    try {
      final granted = await notificationRepositoryInstance
          .requestNotificationPermission();
      _notificationsEnabled = granted;
      notifyListeners();
      return granted;
    } catch (_) {
      return false;
    }
  }

  /// Checks the current status of notification permissions.
  Future<void> checkNotificationsStatus() async {
    final notificationRepositoryInstance = _notificationRepository;
    if (notificationRepositoryInstance == null) return;
    try {
      _notificationsEnabled = await notificationRepositoryInstance
          .areNotificationsEnabled();
      notifyListeners();
    } catch (_) {}
  }

  /// Purges the patient cache in memory, revokes the FCM token, and resets session state.
  Future<void> logout() async {
    try {
      await _notificationRepository?.unregisterDeviceToken();
    } catch (_) {}
    _patientRepository.clearCache();
    _patient = null;
    _errorMessage = null;
    _dniValidationError = null;
    _status = LoadingStatus.initial;
    notifyListeners();
  }
}
