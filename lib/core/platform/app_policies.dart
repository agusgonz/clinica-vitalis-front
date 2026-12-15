/// Encapsulates application rules that are independent of device hardware.
class AppPolicies {
  const AppPolicies();

  /// Shows the offline notice only when cached content can actually be viewed.
  bool shouldShowOfflineBanner({
    required bool hasNetworkConnectivity,
    required bool hasCachedData,
  }) => !hasNetworkConnectivity && hasCachedData;

  /// Cached clinical and profile data must be removed when a session ends.
  bool get shouldPurgeCacheOnLogout => true;
}
