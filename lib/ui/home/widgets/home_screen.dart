import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../core/platform/app_policies.dart';
import '../../../domain/models/app_notification.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/clinical_encounter.dart';
import '../../../domain/models/medical_problem.dart';
import '../../appointments/view_models/appointment_view_model.dart';
import '../../appointments/widgets/appointment_modal.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/view_models/connectivity_view_model.dart';
import '../../core/widgets/offline_banner.dart';
import '../../medical_history/view_models/medical_history_view_model.dart';
import '../../medical_history/widgets/medical_history_modal.dart';
import '../../my_appointments/view_models/my_appointments_view_model.dart';
import '../../my_appointments/widgets/my_appointments_modal.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../../settings/widgets/settings_modal.dart';
import '../view_models/home_view_model.dart';
import 'clinic_header.dart';
import 'latest_encounter_card.dart';
import 'medical_problems_card.dart';
import 'next_appointment_card.dart';
import 'quick_actions_grid.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.viewModel,
    required this.appointmentViewModel,
    required this.myAppointmentsViewModel,
    required this.medicalHistoryViewModel,
    required this.settingsViewModel,
    this.appCapabilities,
    this.appPolicies = const AppPolicies(),
    this.connectivityViewModel,
    this.onLogout,
  });

  final HomeViewModel viewModel;
  final AppointmentViewModel appointmentViewModel;
  final MyAppointmentsViewModel myAppointmentsViewModel;
  final MedicalHistoryViewModel medicalHistoryViewModel;
  final SettingsViewModel settingsViewModel;
  final AppCapabilities? appCapabilities;
  final AppPolicies appPolicies;
  final ConnectivityViewModel? connectivityViewModel;
  final VoidCallback? onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeViewModel _viewModel;
  late final ConnectivityViewModel _connectivityViewModel;
  late final AppLifecycleListener _lifecycleListener;
  bool _ownsConnectivityViewModel = false;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel;
    _viewModel.startConnectivityMonitoring();

    if (widget.connectivityViewModel != null) {
      _connectivityViewModel = widget.connectivityViewModel!;
    } else {
      _ownsConnectivityViewModel = true;
      _connectivityViewModel = ConnectivityViewModel(
        capabilities: widget.appCapabilities ?? AppCapabilities(),
      );
    }

    _viewModel.startRealtimeSync();
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        _viewModel.load(forceRefresh: true, silent: _viewModel.hasCachedData);
        _viewModel.startRealtimeSync();
      },
      onPause: () => _viewModel.stopRealtimeSync(),
      onHide: () => _viewModel.stopRealtimeSync(),
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _viewModel.stopRealtimeSync();
    _viewModel.stopConnectivityMonitoring();
    if (_ownsConnectivityViewModel) {
      _connectivityViewModel.dispose();
    }
    super.dispose();
  }

  void _openAppointmentModal(BuildContext context) {
    _viewModel.hideNotifications();
    final vm = widget.appointmentViewModel;
    if (vm.status != LoadingStatus.success) {
      unawaited(vm.load());
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AppointmentModal(
        viewModel: vm,
        appCapabilities: widget.appCapabilities,
      ),
    ).then((_) {
      if (!mounted) return;
      _viewModel.load(forceRefresh: true, silent: _viewModel.hasCachedData);
    });
  }

  void _openMyAppointmentsModal(BuildContext context) {
    _viewModel.hideNotifications();
    final vm = widget.myAppointmentsViewModel;
    if (vm.status != LoadingStatus.success) {
      unawaited(vm.load(forceRefresh: true));
    } else {
      unawaited(vm.load(forceRefresh: true, silent: vm.hasCachedData));
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MyAppointmentsModal(
        viewModel: vm,
        appCapabilities: widget.appCapabilities,
      ),
    ).then((_) {
      if (!mounted) return;
      _viewModel.load(forceRefresh: true, silent: _viewModel.hasCachedData);
    });
  }

  void _openMedicalHistoryModal(
    BuildContext context, {
    int initialTabIndex = 0,
  }) {
    _viewModel.hideNotifications();
    final vm = widget.medicalHistoryViewModel;
    if (vm.status != LoadingStatus.success) {
      unawaited(vm.load(forceRefresh: true));
    } else {
      unawaited(vm.load(forceRefresh: true, silent: vm.hasCachedData));
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MedicalHistoryModal(
        viewModel: vm,
        appCapabilities: widget.appCapabilities,
        initialTabIndex: initialTabIndex,
      ),
    ).then((_) {
      if (!mounted) return;
      _viewModel.load(forceRefresh: true, silent: _viewModel.hasCachedData);
    });
  }

  void _openSettingsModal(BuildContext context) {
    _viewModel.hideNotifications();
    final vm = widget.settingsViewModel;
    if (vm.status != LoadingStatus.success) {
      unawaited(vm.load());
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SettingsModal(viewModel: vm, onLogout: widget.onLogout),
    );
  }

  Future<void> _confirmAndCancelUpcomingAppointment(
    BuildContext context,
  ) async {
    final appointment = _viewModel.upcomingAppointment;
    if (appointment == null) return;

    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.rose50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.rose600,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '¿Cancelar este turno?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          '¿Estás seguro de que deseas cancelar tu turno con ${appointment.doctor.name} para el ${appointment.dateTime}? Esta acción no se puede revertir.',
          style: const TextStyle(fontSize: 12, color: AppColors.slate600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Volver',
              style: TextStyle(color: AppColors.slate500),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.rose600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Confirmar Cancelación'),
          ),
        ],
      ),
    );

    if (shouldCancel == true && mounted) {
      final success = await _viewModel.cancelAppointment(appointment.id);
      if (context.mounted) {
        if (success) {
          showAppToast(context, 'El turno fue cancelado correctamente');
        } else {
          showAppToast(
            context,
            'No se pudo cancelar el turno. Intenta nuevamente.',
            type: 'danger',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_viewModel, _connectivityViewModel]),
      builder: (context, _) {
        if (_viewModel.status == LoadingStatus.loading &&
            _viewModel.patient == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (_viewModel.status == LoadingStatus.error &&
            _viewModel.patient == null) {
          return Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: _viewModel.load,
                child: const Text('Reintentar'),
              ),
            ),
          );
        }

        final screenWidth = MediaQuery.sizeOf(context).width;
        final isExpanded = screenWidth >= 600;
        final isWideLayout = screenWidth >= 1200;
        return Scaffold(
          backgroundColor: AppColors.slate50,
          body: SafeArea(
            child: Row(
              children: [
                if (isExpanded) ...[
                  NavigationRail(
                    extended: isWideLayout,
                    minExtendedWidth: isWideLayout ? 200 : null,
                    labelType: isWideLayout
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    selectedIndex: 0,
                    onDestinationSelected: (index) {
                      _viewModel.hideNotifications();
                      switch (index) {
                        case 0:
                          showAppToast(context, 'Inicio / Dashboard');
                        case 1:
                          _openAppointmentModal(context);
                        case 2:
                          _openMyAppointmentsModal(context);
                        case 3:
                          _openMedicalHistoryModal(context);
                        case 4:
                          _openSettingsModal(context);
                      }
                    },
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home_rounded),
                        label: Text('Inicio'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.calendar_month_outlined),
                        selectedIcon: Icon(Icons.calendar_month_rounded),
                        label: Text('Pedir Turno'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.event_available_outlined),
                        selectedIcon: Icon(Icons.event_available_rounded),
                        label: Text('Mis Turnos'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.description_outlined),
                        selectedIcon: Icon(Icons.description_rounded),
                        label: Text('Historia clínica'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.settings_outlined),
                        selectedIcon: Icon(Icons.settings_rounded),
                        label: Text('Ajustes'),
                      ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                ],
                Expanded(
                  child: Stack(
                    children: [
                      // Contenido principal scrollable
                      Column(
                        children: [
                          if (isWideLayout)
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1440,
                                ),
                                child: ClinicHeader(
                                  patient: _viewModel.patient,
                                  unreadCount: _viewModel.unreadCount,
                                  onToggleNotifications:
                                      _viewModel.toggleNotifications,
                                ),
                              ),
                            )
                          else
                            ClinicHeader(
                              patient: _viewModel.patient,
                              unreadCount: _viewModel.unreadCount,
                              onToggleNotifications:
                                  _viewModel.toggleNotifications,
                            ),
                          OfflineBanner(
                            viewModel: _connectivityViewModel,
                            hasCachedData: _viewModel.hasCachedData,
                            policies: widget.appPolicies,
                            lastSyncMessage: _viewModel.lastSyncFormatted,
                          ),
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: () => _viewModel.load(
                                forceRefresh: true,
                                silent: _viewModel.hasCachedData,
                              ),
                              child: isWideLayout
                                  ? _WideWebDashboard(
                                      upcomingAppointment:
                                          _viewModel.upcomingAppointment,
                                      activeAppointmentsCount:
                                          _viewModel.activeAppointmentsCount,
                                      isCancelling:
                                          _viewModel.appointmentActionStatus ==
                                          LoadingStatus.loading,
                                      canPerformMutations:
                                          _connectivityViewModel
                                              .canPerformMutations,
                                      latestEncounter:
                                          _viewModel.latestEncounter,
                                      medicalProblems:
                                          _viewModel.medicalProblems,
                                      onBookAppointment: () =>
                                          _openAppointmentModal(context),
                                      onViewAppointments: () =>
                                          _openMyAppointmentsModal(context),
                                      onCancelAppointment: () =>
                                          _confirmAndCancelUpcomingAppointment(
                                            context,
                                          ),
                                      onMedicalHistory: () =>
                                          _openMedicalHistoryModal(context),
                                      onViewAllProblems: () =>
                                          _openMedicalHistoryModal(
                                            context,
                                            initialTabIndex: 1,
                                          ),
                                      onSettings: () =>
                                          _openSettingsModal(context),
                                    )
                                  : ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        16,
                                        16,
                                        30,
                                      ),
                                      children: [
                                        NextAppointmentCard(
                                          appointment:
                                              _viewModel.upcomingAppointment,
                                          isCancelling:
                                              _viewModel
                                                  .appointmentActionStatus ==
                                              LoadingStatus.loading,
                                          canPerformMutations:
                                              _connectivityViewModel
                                                  .canPerformMutations,
                                          onViewDetails: () =>
                                              _openMyAppointmentsModal(context),
                                          onCancelAppointment: () =>
                                              _confirmAndCancelUpcomingAppointment(
                                                context,
                                              ),
                                        ),
                                        const SizedBox(height: 18),
                                        QuickActionsGrid(
                                          activeAppointmentsCount: _viewModel
                                              .activeAppointmentsCount,
                                          onBookAppointment: () =>
                                              _openAppointmentModal(context),
                                          onViewAppointments: () =>
                                              _openMyAppointmentsModal(context),
                                          onMedicalHistory: () =>
                                              _openMedicalHistoryModal(context),
                                          onSettings: () =>
                                              _openSettingsModal(context),
                                        ),
                                        const SizedBox(height: 18),
                                        LatestEncounterCard(
                                          encounter: _viewModel.latestEncounter,
                                          onTap: () =>
                                              _openMedicalHistoryModal(context),
                                        ),
                                        const SizedBox(height: 18),
                                        MedicalProblemsCard(
                                          problems: _viewModel.medicalProblems,
                                          onViewAll: () =>
                                              _openMedicalHistoryModal(
                                                context,
                                                initialTabIndex: 1,
                                              ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),

                      // Floating notifications panel
                      if (_viewModel.showNotifications)
                        Positioned(
                          top: 130,
                          left: 16,
                          right: 16,
                          child: Material(
                            elevation: 12,
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: AppColors.slate100),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Row(
                                        children: [
                                          Icon(
                                            Icons.notifications_rounded,
                                            color: AppColors.skybrand600,
                                            size: 18,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'NOTIFICACIONES',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                              color: AppColors.slate800,
                                            ),
                                          ),
                                        ],
                                      ),
                                      GestureDetector(
                                        onTap: _viewModel.hideNotifications,
                                        child: const Icon(
                                          Icons.close,
                                          size: 18,
                                          color: AppColors.slate400,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(color: AppColors.slate100),
                                  if (_viewModel.notifications.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Text(
                                        'No tienes notificaciones nuevas.',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.slate500,
                                        ),
                                      ),
                                    )
                                  else
                                    for (final notif
                                        in _viewModel.notifications)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8.0,
                                        ),
                                        child: _NotificationItemCard(
                                          notification: notif,
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Fixed Material 3 bottom navigation bar for compact widths (< 600 px)
          bottomNavigationBar: isExpanded
              ? null
              : NavigationBar(
                  selectedIndex: 0,
                  onDestinationSelected: (index) {
                    switch (index) {
                      case 0:
                        _viewModel.hideNotifications();
                        showAppToast(context, 'Inicio / Dashboard');
                      case 1:
                        _openAppointmentModal(context);
                      case 2:
                        _openMyAppointmentsModal(context);
                      case 3:
                        _openMedicalHistoryModal(context);
                      case 4:
                        _openSettingsModal(context);
                    }
                  },
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: 'Inicio',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.calendar_month_rounded),
                      label: 'Pedir Turno',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.event_available_rounded),
                      label: 'Mis Turnos',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.description_outlined),
                      label: 'Historial',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.settings_outlined),
                      label: 'Ajustes',
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _WideWebDashboard extends StatelessWidget {
  const _WideWebDashboard({
    required this.upcomingAppointment,
    required this.activeAppointmentsCount,
    required this.isCancelling,
    required this.canPerformMutations,
    required this.latestEncounter,
    required this.medicalProblems,
    required this.onBookAppointment,
    required this.onViewAppointments,
    required this.onCancelAppointment,
    required this.onMedicalHistory,
    required this.onViewAllProblems,
    required this.onSettings,
  });

  final Appointment? upcomingAppointment;
  final int activeAppointmentsCount;
  final bool isCancelling;
  final bool canPerformMutations;
  final ClinicalEncounter? latestEncounter;
  final List<MedicalProblem> medicalProblems;
  final VoidCallback onBookAppointment;
  final VoidCallback onViewAppointments;
  final VoidCallback onCancelAppointment;
  final VoidCallback onMedicalHistory;
  final VoidCallback onViewAllProblems;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(32),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    NextAppointmentCard(
                      appointment: upcomingAppointment,
                      isCancelling: isCancelling,
                      canPerformMutations: canPerformMutations,
                      onViewDetails: onViewAppointments,
                      onCancelAppointment: onCancelAppointment,
                    ),
                    const SizedBox(height: 24),
                    QuickActionsGrid(
                      activeAppointmentsCount: activeAppointmentsCount,
                      onBookAppointment: onBookAppointment,
                      onViewAppointments: onViewAppointments,
                      onMedicalHistory: onMedicalHistory,
                      onSettings: onSettings,
                    ),
                    const SizedBox(height: 24),
                    LatestEncounterCard(
                      encounter: latestEncounter,
                      onTap: onMedicalHistory,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 2,
                child: MedicalProblemsCard(
                  problems: medicalProblems,
                  onViewAll: onViewAllProblems,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _NotificationItemCard extends StatelessWidget {
  const _NotificationItemCard({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color iconBg;
    Color iconColor;

    switch (notification.type) {
      case NotificationType.appointmentReminder:
        icon = Icons.check_circle_outline;
        iconBg = AppColors.emerald100;
        iconColor = AppColors.emerald600;
        break;
      case NotificationType.resultAvailable:
        icon = Icons.picture_as_pdf_outlined;
        iconBg = AppColors.skybrand100;
        iconColor = AppColors.skybrand600;
        break;
      case NotificationType.general:
        icon = Icons.info_outline;
        iconBg = AppColors.slate100;
        iconColor = AppColors.slate600;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.skybrand50.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: AppColors.slate800,
                  ),
                ),
                Text(
                  notification.message,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.slate500,
                  ),
                ),
                Text(
                  notification.date,
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.slate400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
