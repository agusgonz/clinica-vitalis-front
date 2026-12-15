import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/core/platform/app_policies.dart';

class FakeCapabilities implements AppCapabilities {
  FakeCapabilities({
    required Stream<bool> connectivityChanges,
    this.currentConnectivity = true,
    this.supportsPushNotifications = false,
    this.pushDevicePlatform = 'unknown',
    this.runsInBrowser = false,
  }) : hasNetworkConnectivity = connectivityChanges;

  @override
  final bool supportsPushNotifications;

  @override
  final String pushDevicePlatform;

  @override
  final Stream<bool> hasNetworkConnectivity;

  final bool currentConnectivity;

  @override
  Future<bool> get isNetworkConnectivityAvailable async => currentConnectivity;

  @override
  final bool runsInBrowser;
}

class FakePolicies implements AppPolicies {
  const FakePolicies({
    this.showOfflineBanner = false,
    this.purgeCacheOnLogout = true,
  });

  final bool showOfflineBanner;
  final bool purgeCacheOnLogout;

  @override
  bool shouldShowOfflineBanner({
    required bool hasNetworkConnectivity,
    required bool hasCachedData,
  }) => showOfflineBanner && !hasNetworkConnectivity && hasCachedData;

  @override
  bool get shouldPurgeCacheOnLogout => purgeCacheOnLogout;
}
