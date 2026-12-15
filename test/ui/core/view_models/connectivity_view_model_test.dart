import 'dart:async';

import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/ui/core/view_models/connectivity_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAppCapabilities extends Mock implements AppCapabilities {}

void main() {
  group('ConnectivityViewModel Tests', () {
    test(
      'initializes with online state from isNetworkConnectivityAvailable',
      () async {
        final mockCapabilities = MockAppCapabilities();
        when(() => mockCapabilities.isNetworkConnectivityAvailable)
            .thenAnswer((_) async => true);
        when(() => mockCapabilities.hasNetworkConnectivity)
            .thenAnswer((_) => const Stream.empty());

        final viewModel = ConnectivityViewModel(capabilities: mockCapabilities);
        await pumpEventQueue();

        expect(viewModel.isOnline, isTrue);
        expect(viewModel.canPerformMutations, isTrue);
        viewModel.dispose();
      },
    );

    test('updates isOnline reactively when hasNetworkConnectivity stream emits new state', () async {
      final mockCapabilities = MockAppCapabilities();
      final controller = StreamController<bool>.broadcast();

      when(() => mockCapabilities.isNetworkConnectivityAvailable)
          .thenAnswer((_) async => true);
      when(() => mockCapabilities.hasNetworkConnectivity)
          .thenAnswer((_) => controller.stream);

      final viewModel = ConnectivityViewModel(capabilities: mockCapabilities);
      await pumpEventQueue();

      expect(viewModel.isOnline, isTrue);

      controller.add(false);
      await pumpEventQueue();
      expect(viewModel.isOnline, isFalse);
      expect(viewModel.canPerformMutations, isFalse);

      controller.add(true);
      await pumpEventQueue();
      expect(viewModel.isOnline, isTrue);
      expect(viewModel.canPerformMutations, isTrue);

      viewModel.dispose();
      await controller.close();
    });

    test('E11: dispose() inmediato durante _init() no llama notifyListeners ni suscribe el stream', () async {
      final mockCapabilities = MockAppCapabilities();
      final completer = Completer<bool>();
      final controller = StreamController<bool>.broadcast();

      when(() => mockCapabilities.isNetworkConnectivityAvailable)
          .thenAnswer((_) => completer.future);
      when(() => mockCapabilities.hasNetworkConnectivity)
          .thenAnswer((_) => controller.stream);

      final viewModel = ConnectivityViewModel(capabilities: mockCapabilities);
      viewModel.dispose();

      completer.complete(false);
      await pumpEventQueue();

      expect(viewModel.isOnline, isTrue);
      expect(controller.hasListener, isFalse);
      await controller.close();
    });
  });
}
