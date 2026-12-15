import 'dart:async';

import 'package:clinica_vitalis_app/data/services/connectivity_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockConnectivity extends Mock implements Connectivity {}

void main() {
  group('ConnectivityService & hasAnyNetwork', () {
    test(
      'hasAnyNetwork returns false when list contains only none or is empty',
      () {
        expect(
          ConnectivityService.hasAnyNetwork([ConnectivityResult.none]),
          isFalse,
        );
        expect(ConnectivityService.hasAnyNetwork([]), isFalse);
      },
    );

    test('hasAnyNetwork returns true when wifi, mobile, or other network is present', () {
      expect(
        ConnectivityService.hasAnyNetwork([ConnectivityResult.wifi]),
        isTrue,
      );
      expect(
        ConnectivityService.hasAnyNetwork([
          ConnectivityResult.mobile,
          ConnectivityResult.none,
        ]),
        isTrue,
      );
      expect(
        ConnectivityService.hasAnyNetwork([
          ConnectivityResult.ethernet,
          ConnectivityResult.wifi,
        ]),
        isTrue,
      );
    });

    test(
      'checkConnectivity queries underlying Connectivity instance',
      () async {
        final mockConnectivity = MockConnectivity();
        when(() => mockConnectivity.checkConnectivity())
            .thenAnswer((_) async => [ConnectivityResult.wifi]);

        final service = ConnectivityService(connectivity: mockConnectivity);
        final hasNetwork = await service.checkConnectivity();

        expect(hasNetwork, isTrue);
      },
    );

    test(
      'onConnectivityChanged transforms and filters duplicates with distinct()',
      () async {
        final mockConnectivity = MockConnectivity();
        final controller =
            StreamController<List<ConnectivityResult>>.broadcast();

        when(() => mockConnectivity.onConnectivityChanged)
            .thenAnswer((_) => controller.stream);

        final service = ConnectivityService(connectivity: mockConnectivity);
        final emittedValues = <bool>[];
        final subscription = service.onConnectivityChanged.listen(
          emittedValues.add,
        );

        controller.add([ConnectivityResult.none]); // false
        controller.add([
          ConnectivityResult.none,
        ]); // duplicate false (should be filtered out)
        controller.add([ConnectivityResult.wifi]); // true
        controller.add([
          ConnectivityResult.ethernet,
        ]); // true (duplicate true, filtered out)
        controller.add([ConnectivityResult.none]); // false

        await pumpEventQueue();

        expect(emittedValues, equals([false, true, false]));

        await subscription.cancel();
        await controller.close();
      },
    );
  });
}
