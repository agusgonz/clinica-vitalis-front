import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Reactive network connectivity detection service.
///
/// Exposes a broadcast `Stream<bool>` via `connectivity_plus` transformed with `.distinct()`,
/// allowing the UI to switch reactively between the API and local contingency.
abstract interface class IConnectivityService {
  /// Broadcast reactive stream emitting network interface availability changes.
  Stream<bool> get onConnectivityChanged;

  /// Point-in-time query of current network interface availability.
  Future<bool> checkConnectivity();
}

/// Reactive connectivity service wrapping [Connectivity] from connectivity_plus.
class ConnectivityService implements IConnectivityService {
  ConnectivityService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  /// Pure helper determining if any network interface is present in the results.
  static bool hasAnyNetwork(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  @override
  Stream<bool> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged.map(hasAnyNetwork).distinct();

  @override
  Future<bool> checkConnectivity() async =>
      hasAnyNetwork(await _connectivity.checkConnectivity());
}
