import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/platform/app_capabilities.dart';
import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/auth_interceptor.dart';
import '../network/interceptors/error_interceptor.dart';
import 'auth_token_storage.dart';
import 'background_task_service_contract.dart';
import 'clinical_draft_storage.dart';
import 'clinical_encounter_service.dart';
import 'http_clinical_encounter_service.dart';

/// Recoverable background exception signaling WorkManager to retry later.
class RecoverableBackgroundException implements Exception {
  const RecoverableBackgroundException(this.message);

  final String message;

  @override
  String toString() => 'RecoverableBackgroundException: $message';
}

/// Top-level background isolate entry point for Workmanager.
///
/// Must be annotated with `@pragma('vm:entry-point')` to prevent tree-shaking
/// by the Dart VM ahead-of-time (AOT) compiler when invoked from native Android/iOS background workers.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    return executeBackgroundTask(taskName, inputData);
  });
}

/// Executes persistent background task logic based on [taskName] and [inputData].
///
/// Returns `true` on success or non-recoverable (fatal) errors to finalize the task.
/// Returns `false` on transient network errors to activate WorkManager's automatic retries
/// with exponential backoff.
Future<bool> executeBackgroundTask(
  String taskName,
  Map<String, dynamic>? inputData, {
  Future<void> Function(String taskName, Map<String, dynamic>? inputData)?
  taskHandler,
  ClinicalDraftStorage? draftStorageOverride,
  ClinicalEncounterService? encounterServiceOverride,
  AuthTokenStorage? tokenStorageOverride,
}) async {
  try {
    if (taskHandler != null) {
      await taskHandler(taskName, inputData);
    } else {
      await processDefaultTaskLogic(
        taskName,
        inputData,
        draftStorageOverride: draftStorageOverride,
        encounterServiceOverride: encounterServiceOverride,
        tokenStorageOverride: tokenStorageOverride,
      );
    }
    return true; // Success -> finalize task in WorkManager
  } catch (error) {
    if (isTransientNetworkError(error)) {
      // Returning false signals WorkManager to retry with exponential backoff
      return false;
    }
    // Returning true signals WorkManager that the task encountered a fatal error and should not be retried
    return true;
  }
}

/// Evaluates whether an error represents a transient network failure.
///
/// Returns `true` for temporary connection timeouts, socket errors, or 5xx server errors,
/// which signals WorkManager to retry the task using exponential backoff (returning `false`).
///
/// Returns `false` for non-recoverable or fatal errors (such as 4xx HTTP client errors,
/// unauthorized responses, format exceptions, or malformed data), which signals
/// WorkManager to conclude the task without retrying (returning `true`).
bool isTransientNetworkError(Object error) {
  if (error is RecoverableBackgroundException) {
    return true;
  }

  if (error is SocketException || error is TimeoutException) {
    return true;
  }

  if (error is NetworkConnectionException || error is TimeoutNetworkException) {
    return true;
  }

  if (error is ServerException) {
    return true;
  }

  if (error is ApiException) {
    if (error.statusCode != null && error.statusCode! >= 500) {
      return true;
    }
    if (error.statusCode != null &&
        error.statusCode! >= 400 &&
        error.statusCode! < 500) {
      return false;
    }
  }

  if (error is DioException) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError ||
        (error.error != null && isTransientNetworkError(error.error!))) {
      return true;
    }
    final statusCode = error.response?.statusCode;
    if (statusCode != null) {
      if (statusCode >= 500) return true;
      if (statusCode >= 400 && statusCode < 500) return false;
    }
  }

  if (error is FormatException ||
      error is TypeError ||
      error is ArgumentError ||
      error is StateError ||
      error is NoSuchMethodError) {
    return false;
  }

  final message = error.toString().toLowerCase();
  if (message.contains('socketexception') ||
      message.contains('timeoutexception') ||
      message.contains('connection refused') ||
      message.contains('connection closed') ||
      message.contains('networkisunreachable') ||
      message.contains('hostisdown') ||
      message.contains('timed out') ||
      message.contains('tiempo de espera agotado') ||
      message.contains('sin conexión a internet') ||
      message.contains('500') ||
      message.contains('502') ||
      message.contains('503') ||
      message.contains('504')) {
    return true;
  }

  return false;
}

/// Default background processing logic for known task names.
///
/// MUST strictly maintain memory isolation:
/// - Reads and persists data exclusively via local encrypted storage ([SecureDraftStorage])
///   or isolated task parameters ([inputData]).
/// - NEVER accesses UI Singletons, ViewModels, BuildContext, or global in-memory variables,
///   as the background isolate operates in a completely separate memory space.
Future<void> processDefaultTaskLogic(
  String taskName,
  Map<String, dynamic>? inputData, {
  ClinicalDraftStorage? draftStorageOverride,
  ClinicalEncounterService? encounterServiceOverride,
  AuthTokenStorage? tokenStorageOverride,
}) async {
  final draftStorage = draftStorageOverride ?? SecureClinicalDraftStorage();

  switch (taskName) {
    case 'upload_soap_note':
      Map<String, dynamic>? data = inputData;
      if (data == null) {
        final rawDraft = await draftStorage.loadDraft('pending_soap_encounter');
        if (rawDraft != null && rawDraft.isNotEmpty) {
          try {
            data = jsonDecode(rawDraft) as Map<String, dynamic>;
          } catch (_) {}
        }
      }

      if (data == null || data.isEmpty) {
        throw ArgumentError(
          'No valid SOAP note payload found in background task or isolated local storage.',
        );
      }

      if (encounterServiceOverride != null) {
        await encounterServiceOverride.createEncounter(encounterData: data);
      } else {
        String? accessToken;
        final tokenStorage = tokenStorageOverride ?? SecureAuthTokenStorage();
        try {
          accessToken = await tokenStorage.readAccessToken();
        } catch (_) {}

        if (accessToken == null || accessToken.trim().isEmpty) {
          throw const RecoverableBackgroundException(
            'Missing access token for background SOAP upload; preserving draft for retry.',
          );
        }

        final apiClient = ApiClient(
          interceptors: [
            AuthInterceptor(tokenStorage: tokenStorage),
            ErrorInterceptor(),
          ],
        );
        await HttpClinicalEncounterService(apiClient: apiClient)
            .createEncounter(encounterData: data);
      }

      await draftStorage.clearDraft('pending_soap_encounter');
      break;

    default:
      throw UnsupportedError('Unsupported background task: $taskName');
  }
}

class WorkmanagerTaskService implements IBackgroundTaskService {
  WorkmanagerTaskService({
    Workmanager? workmanager,
    AppCapabilities? capabilities,
  }) : _workmanager = workmanager ?? Workmanager(),
       _capabilities = capabilities ?? AppCapabilities();

  final Workmanager _workmanager;
  final AppCapabilities _capabilities;

  /// Builds WorkManager [Constraints] honoring [requiresNetworkConnected] and [requiresBatteryNotLow].
  @visibleForTesting
  static Constraints buildConstraints({
    required bool requiresNetworkConnected,
    required bool requiresBatteryNotLow,
  }) {
    return Constraints(
      networkType: requiresNetworkConnected
          ? NetworkType.connected
          : NetworkType.notRequired,
      requiresBatteryNotLow: requiresBatteryNotLow,
    );
  }

  @override
  Future<void> initialize(
    void Function() dispatcher, {
    bool isInDebugMode = false,
  }) async {
    if (_capabilities.runsInBrowser) return;
    await _workmanager.initialize(dispatcher);
  }

  @override
  Future<bool> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    Map<String, dynamic>? inputData,
    bool requiresNetworkConnected = true,
    bool requiresBatteryNotLow = true,
  }) async {
    if (_capabilities.runsInBrowser) {
      return false; // Delegated to backend (node-cron) on Web
    }

    // Strict minimum validation: Android Workmanager enforces a strict minimum of 15 minutes.
    if (frequency < const Duration(minutes: 15)) {
      return false;
    }

    try {
      await _workmanager.registerPeriodicTask(
        uniqueName,
        taskName,
        frequency: frequency,
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: buildConstraints(
          requiresNetworkConnected: requiresNetworkConnected,
          requiresBatteryNotLow: requiresBatteryNotLow,
        ),
        inputData: inputData,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> registerOneOffTask({
    required String uniqueName,
    required String taskName,
    Map<String, dynamic>? inputData,
    bool requiresNetworkConnected = true,
    bool requiresBatteryNotLow = true,
  }) async {
    if (_capabilities.runsInBrowser) {
      return false; // Delegated to backend (node-cron) on Web
    }

    try {
      await _workmanager.registerOneOffTask(
        uniqueName,
        taskName,
        existingWorkPolicy: ExistingWorkPolicy.keep,
        constraints: buildConstraints(
          requiresNetworkConnected: requiresNetworkConnected,
          requiresBatteryNotLow: requiresBatteryNotLow,
        ),
        inputData: inputData,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> cancelTask(String uniqueName) async {
    try {
      await _workmanager.cancelByUniqueName(uniqueName);
    } catch (_) {}
  }

  @override
  Future<void> cancelAllTasks() async {
    try {
      await _workmanager.cancelAll();
    } catch (_) {}
  }
}
