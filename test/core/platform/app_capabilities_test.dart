import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppCapabilities', () {
    test('reports push support only for native Android and iOS', () {
      expect(
        AppCapabilities(
          isWeb: false,
          targetPlatform: TargetPlatform.android,
        ).supportsPushNotifications,
        isTrue,
      );
      expect(
        AppCapabilities(
          isWeb: false,
          targetPlatform: TargetPlatform.iOS,
        ).supportsPushNotifications,
        isTrue,
      );
      expect(
        AppCapabilities(
          isWeb: false,
          targetPlatform: TargetPlatform.windows,
        ).supportsPushNotifications,
        isFalse,
      );
      expect(
        AppCapabilities(
          isWeb: true,
          targetPlatform: TargetPlatform.android,
        ).supportsPushNotifications,
        isFalse,
      );
    });

    test('maps pushDevicePlatform to backend enum values', () {
      expect(
        AppCapabilities(
          isWeb: false,
          targetPlatform: TargetPlatform.android,
        ).pushDevicePlatform,
        equals('android'),
      );
      expect(
        AppCapabilities(
          isWeb: false,
          targetPlatform: TargetPlatform.iOS,
        ).pushDevicePlatform,
        equals('ios'),
      );
      expect(
        AppCapabilities(
          isWeb: true,
          targetPlatform: TargetPlatform.android,
        ).pushDevicePlatform,
        equals('web'),
      );
      expect(
        AppCapabilities(
          isWeb: false,
          targetPlatform: TargetPlatform.windows,
        ).pushDevicePlatform,
        equals('unknown'),
      );
    });

    test('identifies browser runtime independently from target platform', () {
      expect(
        AppCapabilities(
          isWeb: true,
          targetPlatform: TargetPlatform.android,
        ).runsInBrowser,
        isTrue,
      );
      expect(
        AppCapabilities(
          isWeb: false,
          targetPlatform: TargetPlatform.linux,
        ).runsInBrowser,
        isFalse,
      );
    });

    test(
      'maps network interface events and removes duplicate states',
      () async {
        final capabilities = AppCapabilities(
          connectivityChanges: () => Stream.fromIterable([
            [ConnectivityResult.wifi],
            [ConnectivityResult.mobile],
            [ConnectivityResult.none],
            [ConnectivityResult.none],
          ]),
        );

        await expectLater(
          capabilities.hasNetworkConnectivity,
          emitsInOrder([true, false, emitsDone]),
        );
      },
    );

    test('checks current network interface availability', () async {
      final connected = AppCapabilities(
        connectivityCheck: () async => [ConnectivityResult.ethernet],
      );
      final disconnected = AppCapabilities(
        connectivityCheck: () async => [ConnectivityResult.none],
      );

      expect(await connected.isNetworkConnectivityAvailable, isTrue);
      expect(await disconnected.isNetworkConnectivityAvailable, isFalse);
    });
  });
}
