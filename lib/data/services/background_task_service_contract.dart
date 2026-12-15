/// Abstract contract interface for background task services (`IBackgroundTaskService`).
///
/// Encapsulates persistent background task scheduling (e.g., via Workmanager),
/// allowing robust test doubles (`FakeBackgroundTaskService`) for unit testing.
abstract interface class IBackgroundTaskService {
  /// Initializes the background task engine.
  Future<void> initialize(
    void Function() callbackDispatcher, {
    bool isInDebugMode = false,
  });

  /// Registers a periodic background task with strict minimum interval validation (>= 15 minutes).
  Future<bool> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    Map<String, dynamic>? inputData,
    bool requiresNetworkConnected = true,
    bool requiresBatteryNotLow = true,
  });

  /// Registers a one-off background task with constraints.
  Future<bool> registerOneOffTask({
    required String uniqueName,
    required String taskName,
    Map<String, dynamic>? inputData,
    bool requiresNetworkConnected = true,
    bool requiresBatteryNotLow = true,
  });

  /// Cancels a background task by its unique name.
  Future<void> cancelTask(String uniqueName);

  /// Cancels all background tasks.
  Future<void> cancelAllTasks();
}
