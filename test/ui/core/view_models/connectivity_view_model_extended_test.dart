import 'dart:async';

import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/ui/core/view_models/connectivity_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAppCapabilities extends Mock implements AppCapabilities {}

void main() {
  group(
    'T013: Fake Connectivity Service & Offline Resilience Extended Tests',
    () {
      test('ConnectivityViewModel gestiona transiciones online/offline y canPerformMutations correctamente', () async {
        final mockCapabilities = MockAppCapabilities();
        final controller = StreamController<bool>.broadcast();

        when(() => mockCapabilities.isNetworkConnectivityAvailable)
            .thenAnswer((_) async => true);
        when(() => mockCapabilities.hasNetworkConnectivity)
            .thenAnswer((_) => controller.stream);

        final viewModel = ConnectivityViewModel(capabilities: mockCapabilities);
        await pumpEventQueue();

        expect(viewModel.isOnline, isTrue);
        expect(viewModel.canPerformMutations, isTrue);

        // Simulate network outage (offline)
        controller.add(false);
        await pumpEventQueue();

        expect(viewModel.isOnline, isFalse);
        expect(viewModel.canPerformMutations, isFalse);

        // Simulate reconnection (online)
        controller.add(true);
        await pumpEventQueue();

        expect(viewModel.isOnline, isTrue);
        expect(viewModel.canPerformMutations, isTrue);

        viewModel.dispose();
        await controller.close();
      });
    },
  );
}
