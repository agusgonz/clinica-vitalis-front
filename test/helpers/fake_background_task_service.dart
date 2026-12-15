import 'package:clinica_vitalis_app/data/services/background_task_service_contract.dart';

class FakeBackgroundTaskService implements IBackgroundTaskService {
  int initializeCallCount = 0;
  final List<Map<String, dynamic>> periodicTasks = [];
  final List<Map<String, dynamic>> oneOffTasks = [];
  final Set<String> cancelledTasks = {};
  bool allTasksCancelled = false;

  @override
  Future<void> initialize(
    void Function() callbackDispatcher, {
    bool isInDebugMode = false,
  }) async {
    initializeCallCount++;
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
    if (frequency < const Duration(minutes: 15)) {
      return false;
    }

    periodicTasks.add({
      'uniqueName': uniqueName,
      'taskName': taskName,
      'frequency': frequency,
      'inputData': inputData,
      'requiresNetworkConnected': requiresNetworkConnected,
      'requiresBatteryNotLow': requiresBatteryNotLow,
    });
    return true;
  }

  @override
  Future<bool> registerOneOffTask({
    required String uniqueName,
    required String taskName,
    Map<String, dynamic>? inputData,
    bool requiresNetworkConnected = true,
    bool requiresBatteryNotLow = true,
  }) async {
    oneOffTasks.add({
      'uniqueName': uniqueName,
      'taskName': taskName,
      'inputData': inputData,
      'requiresNetworkConnected': requiresNetworkConnected,
      'requiresBatteryNotLow': requiresBatteryNotLow,
    });
    return true;
  }

  @override
  Future<void> cancelTask(String uniqueName) async {
    cancelledTasks.add(uniqueName);
    periodicTasks.removeWhere((t) => t['uniqueName'] == uniqueName);
    oneOffTasks.removeWhere((t) => t['uniqueName'] == uniqueName);
  }

  @override
  Future<void> cancelAllTasks() async {
    allTasksCancelled = true;
    periodicTasks.clear();
    oneOffTasks.clear();
  }
}
