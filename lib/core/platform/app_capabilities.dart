import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../data/services/connectivity_service.dart';

/// Detects what the current runtime and device can technically support.
class AppCapabilities {
  AppCapabilities({
    Connectivity? connectivity,
    IConnectivityService? connectivityService,
    bool? isWeb,
    TargetPlatform? targetPlatform,
    Stream<List<ConnectivityResult>> Function()? connectivityChanges,
    Future<List<ConnectivityResult>> Function()? connectivityCheck,
  }) : _connectivityService =
           connectivityService ??
           ConnectivityService(connectivity: connectivity),
       _isWebOverride = isWeb,
       _targetPlatformOverride = targetPlatform,
       _connectivityChanges = connectivityChanges,
       _connectivityCheck = connectivityCheck;

  final IConnectivityService _connectivityService;
  final bool? _isWebOverride;
  final TargetPlatform? _targetPlatformOverride;
  final Stream<List<ConnectivityResult>> Function()? _connectivityChanges;
  final Future<List<ConnectivityResult>> Function()? _connectivityCheck;

  bool get _isWeb => _isWebOverride ?? kIsWeb;
  TargetPlatform get _targetPlatform =>
      _targetPlatformOverride ?? defaultTargetPlatform;

  /// Local notifications and push registration require a native mobile runtime.
  bool get supportsPushNotifications =>
      !_isWeb &&
      (_targetPlatform == TargetPlatform.android ||
          _targetPlatform == TargetPlatform.iOS);

  /// Normalized device platform identifier expected by `/notifications/fcm-token`.
  String get pushDevicePlatform {
    if (_isWeb) return 'web';
    return switch (_targetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => 'unknown',
    };
  }

  /// Emits whether any network interface is available.
  ///
  /// A network interface does not guarantee internet access; API calls must
  /// still handle timeouts and server errors.
  Stream<bool> get hasNetworkConnectivity {
    final changes = _connectivityChanges;
    if (changes != null) {
      return changes().map(ConnectivityService.hasAnyNetwork).distinct();
    }
    return _connectivityService.onConnectivityChanged;
  }

  /// Checks whether a network interface is currently available.
  Future<bool> get isNetworkConnectivityAvailable async {
    final check = _connectivityCheck;
    if (check != null) {
      return ConnectivityService.hasAnyNetwork(await check());
    }
    return _connectivityService.checkConnectivity();
  }

  /// Indicates that the app is running in a browser, including mobile browsers.
  bool get runsInBrowser => _isWeb;
}
