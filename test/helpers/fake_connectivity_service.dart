import 'dart:async';

import 'package:clinica_vitalis_app/data/services/connectivity_service.dart';

/// In-memory test double for [IConnectivityService] to test connectivity without native plugins.
class FakeConnectivityService implements IConnectivityService {
  FakeConnectivityService({bool initialOnline = true})
    : _isOnline = initialOnline;

  bool _isOnline;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  bool get isOnline => _isOnline;

  /// Emits a new connectivity state to subscribers.
  void setConnectivity(bool online) {
    if (_isOnline != online) {
      _isOnline = online;
      _controller.add(online);
    }
  }

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  @override
  Future<bool> checkConnectivity() async => _isOnline;

  void dispose() {
    _controller.close();
  }
}
