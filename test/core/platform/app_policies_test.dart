import 'package:clinica_vitalis_app/core/platform/app_policies.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppPolicies', () {
    const policies = AppPolicies();

    test('shows offline banner only when cached data can be viewed', () {
      expect(
        policies.shouldShowOfflineBanner(
          hasNetworkConnectivity: false,
          hasCachedData: true,
        ),
        isTrue,
      );
      expect(
        policies.shouldShowOfflineBanner(
          hasNetworkConnectivity: true,
          hasCachedData: true,
        ),
        isFalse,
      );
      expect(
        policies.shouldShowOfflineBanner(
          hasNetworkConnectivity: false,
          hasCachedData: false,
        ),
        isFalse,
      );
    });

    test('requires cache purge when session ends', () {
      expect(policies.shouldPurgeCacheOnLogout, isTrue);
    });
  });
}
