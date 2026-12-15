import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/ui/core/view_models/connectivity_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_connectivity_service.dart';

void main() {
  group('FakeConnectivityService & AppCapabilities integration', () {
    late FakeConnectivityService fakeService;
    late AppCapabilities capabilities;

    setUp(() {
      fakeService = FakeConnectivityService(initialOnline: true);
      capabilities = AppCapabilities(connectivityService: fakeService);
    });

    tearDown(() {
      fakeService.dispose();
    });

    test('initial connectivity is reported accurately', () async {
      expect(await fakeService.checkConnectivity(), isTrue);
      expect(await capabilities.isNetworkConnectivityAvailable, isTrue);
    });

    test('emits transitions when setConnectivity is invoked', () async {
      final emissions = <bool>[];
      final sub = capabilities.hasNetworkConnectivity.listen(emissions.add);

      fakeService.setConnectivity(false);
      fakeService.setConnectivity(
        false,
      ); // Duplicate, ignored by setConnectivity
      fakeService.setConnectivity(true);

      await pumpEventQueue();

      expect(emissions, equals([false, true]));
      expect(await capabilities.isNetworkConnectivityAvailable, isTrue);

      await sub.cancel();
    });

    test(
      'ConnectivityViewModel updates reactively with FakeConnectivityService',
      () async {
        final viewModel = ConnectivityViewModel(capabilities: capabilities);

        await pumpEventQueue();
        expect(viewModel.isOnline, isTrue);
        expect(viewModel.canPerformMutations, isTrue);

        fakeService.setConnectivity(false);
        await pumpEventQueue();

        expect(viewModel.isOnline, isFalse);
        expect(viewModel.canPerformMutations, isFalse);

        fakeService.setConnectivity(true);
        await pumpEventQueue();

        expect(viewModel.isOnline, isTrue);
        expect(viewModel.canPerformMutations, isTrue);

        viewModel.dispose();
      },
    );
  });
}
