import 'package:flutter/material.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../domain/models/appointment.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/view_models/connectivity_view_model.dart';
import '../../core/widgets/modal_error_state.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../../core/widgets/modal_sheet_header.dart';
import '../../core/widgets/offline_banner.dart';
import '../view_models/my_appointments_view_model.dart';

enum AppointmentsTab { upcoming, history }

class MyAppointmentsModal extends StatefulWidget {
  const MyAppointmentsModal({
    super.key,
    required this.viewModel,
    this.connectivityViewModel,
    this.appCapabilities,
  });

  final MyAppointmentsViewModel viewModel;
  final ConnectivityViewModel? connectivityViewModel;
  final AppCapabilities? appCapabilities;

  @override
  State<MyAppointmentsModal> createState() => _MyAppointmentsModalState();
}

class _MyAppointmentsModalState extends State<MyAppointmentsModal> {
  AppointmentsTab _selectedTab = AppointmentsTab.upcoming;
  late final ConnectivityViewModel _connectivityViewModel;
  bool _ownsConnectivityViewModel = false;

  void _onTabChanged(AppointmentsTab tab) {
    setState(() {
      _selectedTab = tab;
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.connectivityViewModel != null) {
      _connectivityViewModel = widget.connectivityViewModel!;
    } else {
      _ownsConnectivityViewModel = true;
      _connectivityViewModel = ConnectivityViewModel(
        capabilities: widget.appCapabilities ?? AppCapabilities(),
      );
    }
  }

  @override
  void dispose() {
    if (_ownsConnectivityViewModel) {
      _connectivityViewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _confirmAndCancelAppointment(
    BuildContext context,
    Appointment appointment,
  ) async {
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
            child: const Text(
              'Sí, cancelar turno',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (shouldCancel == true && context.mounted) {
      final success = await widget.viewModel.cancelAppointment(appointment.id);
      if (context.mounted) {
        if (success) {
          ToastHelper.showSuccess(context, 'Turno cancelado con éxito.');
        } else {
          ToastHelper.showError(
            context,
            'No se pudo cancelar el turno. Intenta nuevamente.',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, _connectivityViewModel]),
      builder: (context, _) {
        final upcoming = widget.viewModel.upcomingAppointments;
        final past = widget.viewModel.pastAppointments;

        return ModalEscapeWrapper(
          child: Container(
            height: MediaQuery.sizeOf(context).height * 0.88,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
              ),
            ),
            child: Column(
              children: [
                OfflineBanner(
                  viewModel: _connectivityViewModel,
                  hasCachedData: widget.viewModel.hasCachedData,
                  lastSyncMessage: widget.viewModel.lastSyncFormatted,
                ),
                const SizedBox(height: 8),
                ModalSheetHeader(
                  title: 'Mis Turnos Agendados',
                  icon: Icons.event_available_rounded,
                  iconBgColor: AppColors.emerald100,
                  iconColor: AppColors.emerald600,
                  onClose: () => Navigator.pop(context),
                ),
                const SizedBox(height: 8),
                _AppointmentsTabSelector(
                  selectedTab: _selectedTab,
                  upcomingCount: upcoming.length,
                  historyCount: past.length,
                  onTabChanged: _onTabChanged,
                ),
                const SizedBox(height: 14),
                Expanded(
                  child:
                      widget.viewModel.status == LoadingStatus.loading &&
                          !widget.viewModel.hasCachedData
                      ? const Center(child: CircularProgressIndicator())
                      : widget.viewModel.status == LoadingStatus.error &&
                            !widget.viewModel.hasCachedData
                      ? ModalErrorState(
                          message:
                              widget.viewModel.errorMessage ??
                              'No se pudieron cargar tus turnos.',
                          onRetry: widget.viewModel.load,
                        )
                      : RefreshIndicator(
                          onRefresh: () => widget.viewModel.load(
                            forceRefresh: true,
                            silent: widget.viewModel.hasCachedData,
                          ),
                          child: _selectedTab == AppointmentsTab.upcoming
                              ? _UpcomingAppointmentsList(
                                  appointments: upcoming,
                                  canPerformMutations: _connectivityViewModel
                                      .canPerformMutations,
                                  isActionLoading:
                                      widget.viewModel.actionStatus ==
                                      LoadingStatus.loading,
                                  onCancelAppointment: (appointment) =>
                                      _confirmAndCancelAppointment(
                                        context,
                                        appointment,
                                      ),
                                )
                              : _HistoricalAppointmentsList(appointments: past),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UpcomingAppointmentsList extends StatelessWidget {
  const _UpcomingAppointmentsList({
    required this.appointments,
    required this.canPerformMutations,
    required this.isActionLoading,
    required this.onCancelAppointment,
  });

  final List<Appointment> appointments;
  final bool canPerformMutations;
  final bool isActionLoading;
  final ValueChanged<Appointment> onCancelAppointment;

  @override
  Widget build(BuildContext context) {
    if (appointments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 80),
          _EmptyAppointmentsPlaceholder(
            icon: Icons.event_busy_rounded,
            title: 'Sin turnos próximos',
            message: 'No tenés citas médicas pendientes de atención.',
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: appointments.length,
      itemBuilder: (context, index) {
        final appointment = appointments[index];
        return _ActiveAppointmentCard(
          appointment: appointment,
          canCancel: canPerformMutations && !isActionLoading,
          onCancel: () => onCancelAppointment(appointment),
        );
      },
    );
  }
}

class _HistoricalAppointmentsList extends StatelessWidget {
  const _HistoricalAppointmentsList({required this.appointments});

  final List<Appointment> appointments;

  @override
  Widget build(BuildContext context) {
    if (appointments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 80),
          _EmptyAppointmentsPlaceholder(
            icon: Icons.history_rounded,
            title: 'Historial vacío',
            message: 'No registrás turnos anteriores completados o cancelados.',
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: appointments.length,
      itemBuilder: (context, index) =>
          _HistoricalAppointmentCard(appointment: appointments[index]),
    );
  }
}

class _ActiveAppointmentCard extends StatelessWidget {
  const _ActiveAppointmentCard({
    required this.appointment,
    required this.canCancel,
    required this.onCancel,
  });

  final Appointment appointment;
  final bool canCancel;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.skybrand50.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.skybrand200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.network(
                      appointment.doctor.photoUrl,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 40,
                        height: 40,
                        color: AppColors.slate200,
                        child: const Icon(
                          Icons.person,
                          color: AppColors.slate400,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.doctor.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.slate800,
                        ),
                      ),
                      Text(
                        '${appointment.doctor.specialty} • ${appointment.doctor.medicalLicense.isNotEmpty ? appointment.doctor.medicalLicense : appointment.doctor.branch}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.skybrand600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.emerald100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'CONFIRMADO',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: AppColors.emerald600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.skybrand100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 12,
                      color: AppColors.skybrand500,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      appointment.dateTime,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.apartment_rounded,
                      size: 12,
                      color: AppColors.skybrand500,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${appointment.office} - ${appointment.branch}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: canCancel ? onCancel : null,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.rose100),
                    backgroundColor: AppColors.rose50,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Cancelar Turno',
                    style: TextStyle(
                      color: AppColors.rose600,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () =>
                      showAppToast(context, 'Comprobante descargado'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.skybrand600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Ver Comprobante',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoricalAppointmentCard extends StatelessWidget {
  const _HistoricalAppointmentCard({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final isCancelled = appointment.status == AppointmentStatus.cancelled;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isCancelled ? AppColors.rose100 : AppColors.slate200,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isCancelled ? 'CANCELADO' : 'FINALIZADO',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: isCancelled ? AppColors.rose600 : AppColors.slate600,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.network(
                  appointment.doctor.photoUrl,
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 36,
                    height: 36,
                    color: AppColors.slate200,
                    child: const Icon(
                      Icons.person,
                      color: AppColors.slate400,
                      size: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appointment.doctor.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.slate800,
                    ),
                  ),
                  Text(
                    '${appointment.doctor.specialty} • ${appointment.dateTime}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppointmentsTabSelector extends StatelessWidget {
  const _AppointmentsTabSelector({
    required this.selectedTab,
    required this.upcomingCount,
    required this.historyCount,
    required this.onTabChanged,
  });

  final AppointmentsTab selectedTab;
  final int upcomingCount;
  final int historyCount;
  final ValueChanged<AppointmentsTab> onTabChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.slate100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              label: 'Próximos ($upcomingCount)',
              icon: Icons.calendar_today_rounded,
              isSelected: selectedTab == AppointmentsTab.upcoming,
              onTap: () => onTabChanged(AppointmentsTab.upcoming),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _TabButton(
              label: 'Historial ($historyCount)',
              icon: Icons.history_rounded,
              isSelected: selectedTab == AppointmentsTab.history,
              onTap: () => onTabChanged(AppointmentsTab.history),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? AppColors.emerald600 : AppColors.slate500,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? AppColors.slate800 : AppColors.slate500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAppointmentsPlaceholder extends StatelessWidget {
  const _EmptyAppointmentsPlaceholder({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.slate100,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppColors.slate400),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.slate700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.slate500),
            ),
          ],
        ),
      ),
    );
  }
}
