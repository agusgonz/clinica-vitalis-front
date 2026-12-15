import 'package:flutter/material.dart';

import '../../../core/platform/app_policies.dart';
import '../theme/app_colors.dart';
import '../view_models/connectivity_view_model.dart';

/// Non-intrusive banner displayed at the top of main screens or globally when offline.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({
    super.key,
    required this.viewModel,
    this.policies = const AppPolicies(),
    this.hasCachedData = true,
    this.lastSyncMessage,
  });

  final ConnectivityViewModel viewModel;
  final AppPolicies policies;
  final bool hasCachedData;
  final String? lastSyncMessage;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final show = policies.shouldShowOfflineBanner(
          hasNetworkConnectivity: viewModel.isOnline,
          hasCachedData: hasCachedData,
        );
        if (!show) {
          return const SizedBox.shrink();
        }
        return Container(
          key: const Key('offline_banner'),
          width: double.infinity,
          color: AppColors.amber800,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off_rounded, color: Colors.white, size: 16),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Modo sin conexión - Visualizando copia local',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (lastSyncMessage != null && lastSyncMessage!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  lastSyncMessage!,
                  key: const Key('offline_banner_last_sync'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Global wrapper widget to display [OfflineBanner] permanently at the top of any view hierarchy.
class GlobalOfflineBanner extends StatelessWidget {
  const GlobalOfflineBanner({
    super.key,
    required this.viewModel,
    this.policies = const AppPolicies(),
    this.hasCachedData = true,
    this.lastSyncMessage,
    required this.child,
  });

  final ConnectivityViewModel viewModel;
  final AppPolicies policies;
  final bool hasCachedData;
  final String? lastSyncMessage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        OfflineBanner(
          viewModel: viewModel,
          policies: policies,
          hasCachedData: hasCachedData,
          lastSyncMessage: lastSyncMessage,
        ),
        Expanded(child: child),
      ],
    );
  }
}
