import 'dart:async';

import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';

class ClinicalEventBus {
  final StreamController<ClinicalEvent> _controller =
      StreamController<ClinicalEvent>.broadcast();

  Stream<T> on<T extends ClinicalEvent>() {
    return _controller.stream.where((event) => event is T).cast<T>();
  }

  void emit(ClinicalEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}
