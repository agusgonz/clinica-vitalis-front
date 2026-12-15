import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/app_capabilities.dart';

/// ViewModel managing reactive connectivity state for the presentation layer.
class ConnectivityViewModel extends ChangeNotifier {
  ConnectivityViewModel({required AppCapabilities capabilities})
    : _capabilities = capabilities {
    _init();
  }

  final AppCapabilities _capabilities;
  StreamSubscription<bool>? _connectivitySubscription;

  bool _isOnline = true;
  bool _isDisposed = false;

  /// Returns whether the device currently has active network connectivity.
  bool get isOnline => _isOnline;

  /// Semantic helper indicating whether critical write/mutation actions are allowed.
  bool get canPerformMutations => _isOnline;

  Future<void> _init() async {
    try {
      final available = await _capabilities.isNetworkConnectivityAvailable;
      if (_isDisposed) return;
      _isOnline = available;
      notifyListeners();
    } catch (_) {
      if (_isDisposed) return;
      _isOnline = true;
    }

    if (_isDisposed) return;
    _connectivitySubscription = _capabilities.hasNetworkConnectivity.listen((
      online,
    ) {
      if (_isDisposed) return;
      if (_isOnline != online) {
        _isOnline = online;
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    super.dispose();
  }
}
