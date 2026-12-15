import 'package:flutter/material.dart';

import '../../../domain/models/appointment.dart';
import '../../../domain/models/doctor.dart';
import '../../../domain/models/patient.dart';
import '../../../domain/models/time_slot.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/widgets/modal_error_state.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../view_models/admin_appointments_view_model.dart';

/// Full-screen / modal administrative appointments monitor with real-time updates,
/// hourly practitioner/office grid, weekly calendar, and multi-criteria filtering.
class AdminAppointmentsScreen extends StatefulWidget {
  const AdminAppointmentsScreen({
    super.key,
    required this.viewModel,
    this.canPerformMutations = true,
    this.onCreateCounterAppointment,
    this.onRescheduleAppointment,
    this.onCancelAppointment,
  });

  final AdminAppointmentsViewModel viewModel;
  final bool canPerformMutations;
  final VoidCallback? onCreateCounterAppointment;
  final Future<void> Function(Appointment appointment)? onRescheduleAppointment;
  final Future<void> Function(Appointment appointment)? onCancelAppointment;

  @override
  State<AdminAppointmentsScreen> createState() =>
      _AdminAppointmentsScreenState();
}

class _AdminAppointmentsScreenState extends State<AdminAppointmentsScreen> {
  late final TextEditingController _patientSearchController;

  @override
  void initState() {
    super.initState();
    _patientSearchController = TextEditingController(
      text: widget.viewModel.patientQuery,
    );
    if (widget.viewModel.status == LoadingStatus.initial) {
      widget.viewModel.load();
    }
    widget.viewModel.startRealtimeMonitoring();
  }

  @override
  void dispose() {
    widget.viewModel.stopRealtimeMonitoring();
    _patientSearchController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = widget.viewModel.selectedDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) {
      widget.viewModel.setDateFilter(picked);
    }
  }

  Future<void> _handleCounterBooking() async {
    if (widget.onCreateCounterAppointment != null) {
      widget.onCreateCounterAppointment!();
      return;
    }
    final booked = await showDialog<bool>(
      context: context,
      builder: (_) => _CounterBookingDialog(viewModel: widget.viewModel),
    );
    if (booked == true && mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ToastHelper.showSuccess(context, 'Turno registrado en mostrador.');
    }
  }

  Future<void> _handleReschedule(Appointment appointment) async {
    if (widget.onRescheduleAppointment != null) {
      await widget.onRescheduleAppointment!(appointment);
      return;
    }
    final rescheduled = await showDialog<bool>(
      context: context,
      builder: (_) => _RescheduleAppointmentDialog(
        viewModel: widget.viewModel,
        appointment: appointment,
      ),
    );
    if (rescheduled == true && mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ToastHelper.showSuccess(context, 'Turno reprogramado correctamente.');
    }
  }

  Future<void> _handleCancel(Appointment appointment) async {
    if (widget.onCancelAppointment != null) {
      await widget.onCancelAppointment!(appointment);
      return;
    }
    final patient = widget.viewModel.patientFor(appointment);
    final patientName = patient?.name ?? 'Paciente ${appointment.patientId}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancelar turno'),
        content: Text(
          '¿Confirmás la cancelación administrativa del turno de $patientName con ${appointment.doctor.name} (${appointment.dateTime})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose600),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmar cancelación'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final cancelled = await widget.viewModel.cancelAppointment(appointment.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    if (cancelled) {
      ToastHelper.showSuccess(context, 'Turno cancelado administrativamente.');
    } else {
      ToastHelper.showError(
        context,
        widget.viewModel.mutationErrorMessage ??
            'No se pudo cancelar el turno.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final viewModel = widget.viewModel;
        final filtered = viewModel.filteredAppointments;

        return ModalEscapeWrapper(
          child: Scaffold(
            backgroundColor: AppColors.slate50,
            appBar: AppBar(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.slate800,
              elevation: 0,
              title: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Agenda de turnos',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Monitor integral en tiempo real',
                    style: TextStyle(fontSize: 11, color: AppColors.slate500),
                  ),
                ],
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilledButton.icon(
                    key: const Key('admin_counter_book_button'),
                    onPressed: widget.canPerformMutations
                        ? _handleCounterBooking
                        : null,
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: const Text('Agendar turno'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.skybrand600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar agenda',
                  onPressed: () => viewModel.load(forceRefresh: true),
                  icon: const Icon(Icons.refresh_rounded),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            body: Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ViewModeHeader(
                        viewMode: viewModel.viewMode,
                        totalVisible: filtered.length,
                        onViewModeChanged: viewModel.setViewMode,
                      ),
                      const SizedBox(height: 10),
                      _FiltersBar(
                        patientController: _patientSearchController,
                        doctors: viewModel.doctors,
                        selectedDoctorId: viewModel.selectedDoctorId,
                        selectedStatus: viewModel.selectedStatus,
                        selectedDate: viewModel.selectedDate,
                        hasActiveFilters: viewModel.hasActiveFilters,
                        onPatientQueryChanged: viewModel.setPatientQuery,
                        onDoctorChanged: viewModel.selectDoctorFilter,
                        onStatusChanged: viewModel.selectStatusFilter,
                        onPickDate: _pickDate,
                        onClearDate: () => viewModel.setDateFilter(null),
                        onClearAll: () {
                          _patientSearchController.clear();
                          viewModel.clearFilters();
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.slate200),
                Expanded(
                  child: _MonitorBody(
                    viewModel: viewModel,
                    filtered: filtered,
                    canPerformMutations: widget.canPerformMutations,
                    onRescheduleAppointment: _handleReschedule,
                    onCancelAppointment: _handleCancel,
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

class _ViewModeHeader extends StatelessWidget {
  const _ViewModeHeader({
    required this.viewMode,
    required this.totalVisible,
    required this.onViewModeChanged,
  });

  final AdminAppointmentsViewMode viewMode;
  final int totalVisible;
  final ValueChanged<AdminAppointmentsViewMode> onViewModeChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        SegmentedButton<AdminAppointmentsViewMode>(
          segments: const [
            ButtonSegment(
              value: AdminAppointmentsViewMode.hourlyGrid,
              icon: Icon(Icons.grid_view_rounded, size: 16),
              label: Text('Grilla horaria'),
            ),
            ButtonSegment(
              value: AdminAppointmentsViewMode.weeklyCalendar,
              icon: Icon(Icons.calendar_view_week_rounded, size: 16),
              label: Text('Calendario semanal'),
            ),
          ],
          selected: {viewMode},
          onSelectionChanged: (selection) {
            if (selection.isNotEmpty) {
              onViewModeChanged(selection.first);
            }
          },
        ),
        Text(
          '$totalVisible turnos',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.slate600,
          ),
        ),
      ],
    );
  }
}

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.patientController,
    required this.doctors,
    required this.selectedDoctorId,
    required this.selectedStatus,
    required this.selectedDate,
    required this.hasActiveFilters,
    required this.onPatientQueryChanged,
    required this.onDoctorChanged,
    required this.onStatusChanged,
    required this.onPickDate,
    required this.onClearDate,
    required this.onClearAll,
  });

  final TextEditingController patientController;
  final List<Doctor> doctors;
  final String? selectedDoctorId;
  final AppointmentStatus? selectedStatus;
  final DateTime? selectedDate;
  final bool hasActiveFilters;
  final ValueChanged<String> onPatientQueryChanged;
  final ValueChanged<String?> onDoctorChanged;
  final ValueChanged<AppointmentStatus?> onStatusChanged;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;
  final VoidCallback onClearAll;

  String _formatDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd/$mm/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 240,
          child: TextField(
            controller: patientController,
            onChanged: onPatientQueryChanged,
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Paciente',
              hintText: 'Nombre, DNI o ID',
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: patientController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar paciente',
                      onPressed: () {
                        patientController.clear();
                        onPatientQueryChanged('');
                      },
                      icon: const Icon(Icons.close, size: 16),
                    ),
            ),
          ),
        ),
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String?>(
            key: const Key('admin_doctor_filter_dropdown'),
            initialValue: doctors.any((d) => d.id == selectedDoctorId)
                ? selectedDoctorId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              labelText: 'Profesional',
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Todos los profesionales'),
              ),
              ...doctors.map(
                (doctor) => DropdownMenuItem<String?>(
                  value: doctor.id,
                  child: Text(doctor.name, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: onDoctorChanged,
          ),
        ),
        SizedBox(
          width: 170,
          child: DropdownButtonFormField<AppointmentStatus?>(
            key: const Key('admin_status_filter_dropdown'),
            initialValue: selectedStatus,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              labelText: 'Estado',
            ),
            items: const [
              DropdownMenuItem<AppointmentStatus?>(
                value: null,
                child: Text('Todos'),
              ),
              DropdownMenuItem(
                value: AppointmentStatus.booked,
                child: Text('Reservado'),
              ),
              DropdownMenuItem(
                value: AppointmentStatus.attended,
                child: Text('Atendido'),
              ),
              DropdownMenuItem(
                value: AppointmentStatus.cancelled,
                child: Text('Cancelado'),
              ),
            ],
            onChanged: onStatusChanged,
          ),
        ),
        InputChip(
          key: const Key('admin_date_filter_chip'),
          avatar: const Icon(Icons.calendar_today_outlined, size: 16),
          label: Text(
            selectedDate == null ? 'Fecha: Todas' : _formatDate(selectedDate!),
          ),
          onPressed: onPickDate,
          onDeleted: selectedDate == null ? null : onClearDate,
        ),
        if (hasActiveFilters)
          TextButton.icon(
            onPressed: onClearAll,
            icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
            label: const Text('Limpiar filtros'),
          ),
      ],
    );
  }
}

class _MonitorBody extends StatelessWidget {
  const _MonitorBody({
    required this.viewModel,
    required this.filtered,
    required this.canPerformMutations,
    this.onRescheduleAppointment,
    this.onCancelAppointment,
  });

  final AdminAppointmentsViewModel viewModel;
  final List<Appointment> filtered;
  final bool canPerformMutations;
  final Future<void> Function(Appointment appointment)? onRescheduleAppointment;
  final Future<void> Function(Appointment appointment)? onCancelAppointment;

  @override
  Widget build(BuildContext context) {
    if (viewModel.status == LoadingStatus.loading &&
        viewModel.appointments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.status == LoadingStatus.error &&
        viewModel.appointments.isEmpty) {
      return ModalErrorState(
        message:
            viewModel.errorMessage ?? 'No se pudo cargar la agenda de turnos.',
        onRetry: () => viewModel.load(forceRefresh: true),
      );
    }

    if (viewModel.viewMode == AdminAppointmentsViewMode.weeklyCalendar) {
      return _WeeklyCalendarView(
        viewModel: viewModel,
        canPerformMutations: canPerformMutations,
        onRescheduleAppointment: onRescheduleAppointment,
        onCancelAppointment: onCancelAppointment,
      );
    }

    if (filtered.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No hay turnos que coincidan con los filtros seleccionados.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.slate500),
          ),
        ),
      );
    }

    return _HourlyGridView(
      viewModel: viewModel,
      canPerformMutations: canPerformMutations,
      onRescheduleAppointment: onRescheduleAppointment,
      onCancelAppointment: onCancelAppointment,
    );
  }
}

class _HourlyGridView extends StatelessWidget {
  const _HourlyGridView({
    required this.viewModel,
    required this.canPerformMutations,
    this.onRescheduleAppointment,
    this.onCancelAppointment,
  });

  final AdminAppointmentsViewModel viewModel;
  final bool canPerformMutations;
  final Future<void> Function(Appointment appointment)? onRescheduleAppointment;
  final Future<void> Function(Appointment appointment)? onCancelAppointment;

  @override
  Widget build(BuildContext context) {
    final columns = viewModel.gridColumns;
    final rows = viewModel.gridTimeRows;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SizedBox(
                    width: 84,
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'Horario',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.slate700,
                        ),
                      ),
                    ),
                  ),
                  ...columns.map(
                    (col) => Container(
                      width: 240,
                      margin: const EdgeInsets.only(left: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            col.doctorName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.slate800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            col.office,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.skybrand700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...rows.map(
                (timeRow) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 84,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12, left: 8),
                          child: Text(
                            timeRow,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.slate700,
                            ),
                          ),
                        ),
                      ),
                      ...columns.map((col) {
                        final cellAppointments = viewModel.appointmentsForCell(
                          timeRow,
                          col,
                        );
                        return Container(
                          width: 240,
                          margin: const EdgeInsets.only(left: 10),
                          constraints: const BoxConstraints(minHeight: 74),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: cellAppointments.isEmpty
                                ? Colors.white.withValues(alpha: 0.6)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.slate200),
                          ),
                          child: cellAppointments.isEmpty
                              ? const Center(
                                  child: Text(
                                    'Disponible',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.slate400,
                                    ),
                                  ),
                                )
                              : Column(
                                  children: cellAppointments
                                      .map(
                                        (
                                          appointment,
                                        ) => _MonitorAppointmentCard(
                                          appointment: appointment,
                                          patient: viewModel.patientFor(
                                            appointment,
                                          ),
                                          timeLabel: timeRow,
                                          canPerformMutations:
                                              canPerformMutations,
                                          onReschedule:
                                              onRescheduleAppointment == null
                                              ? null
                                              : () => onRescheduleAppointment!(
                                                  appointment,
                                                ),
                                          onCancel: onCancelAppointment == null
                                              ? null
                                              : () => onCancelAppointment!(
                                                  appointment,
                                                ),
                                        ),
                                      )
                                      .toList(),
                                ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyCalendarView extends StatelessWidget {
  const _WeeklyCalendarView({
    required this.viewModel,
    required this.canPerformMutations,
    this.onRescheduleAppointment,
    this.onCancelAppointment,
  });

  final AdminAppointmentsViewModel viewModel;
  final bool canPerformMutations;
  final Future<void> Function(Appointment appointment)? onRescheduleAppointment;
  final Future<void> Function(Appointment appointment)? onCancelAppointment;

  static const _weekdayNames = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  String _formatShortDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd/$mm';
  }

  @override
  Widget build(BuildContext context) {
    final days = viewModel.weekDays;
    final rangeLabel =
        'Semana ${_formatShortDate(days.first)} - ${_formatShortDate(days.last)}';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Semana anterior',
                onPressed: () => viewModel.shiftWeek(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  rangeLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: AppColors.slate800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Semana siguiente',
                onPressed: () => viewModel.shiftWeek(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: days.map((day) {
                final dayAppointments = viewModel.appointmentsForDay(day);
                final weekdayLabel = _weekdayNames[day.weekday - 1];
                return Container(
                  width: 240,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$weekdayLabel ${_formatShortDate(day)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.slate800,
                            ),
                          ),
                          Text(
                            '${dayAppointments.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.skybrand700,
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: AppColors.slate100),
                      if (dayAppointments.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Sin turnos programados',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.slate400,
                            ),
                          ),
                        )
                      else
                        ...dayAppointments.map(
                          (appointment) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _MonitorAppointmentCard(
                              appointment: appointment,
                              patient: viewModel.patientFor(appointment),
                              timeLabel: viewModel.formatTimeLabel(appointment),
                              canPerformMutations: canPerformMutations,
                              onReschedule: onRescheduleAppointment == null
                                  ? null
                                  : () => onRescheduleAppointment!(appointment),
                              onCancel: onCancelAppointment == null
                                  ? null
                                  : () => onCancelAppointment!(appointment),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}

class _MonitorAppointmentCard extends StatelessWidget {
  const _MonitorAppointmentCard({
    required this.appointment,
    required this.patient,
    required this.timeLabel,
    required this.canPerformMutations,
    this.onReschedule,
    this.onCancel,
  });

  final Appointment appointment;
  final Patient? patient;
  final String timeLabel;
  final bool canPerformMutations;
  final VoidCallback? onReschedule;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final (bgColor, textColor) = switch (appointment.status) {
      AppointmentStatus.booked => (AppColors.emerald50, AppColors.emerald600),
      AppointmentStatus.attended => (
        AppColors.skybrand50,
        AppColors.skybrand700,
      ),
      AppointmentStatus.cancelled => (AppColors.rose50, AppColors.rose600),
    };

    final patientDisplay = patient?.name ?? 'Paciente ${appointment.patientId}';
    final isMutable =
        canPerformMutations && appointment.status == AppointmentStatus.booked;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                timeLabel,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.slate800,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  appointment.status.label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            patientDisplay,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.slate800,
            ),
          ),
          Text(
            '${appointment.doctor.name} · ${appointment.office}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.slate500),
          ),
          if (appointment.reason.isNotEmpty)
            Text(
              appointment.reason,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.slate500),
            ),
          if (isMutable && (onReschedule != null || onCancel != null)) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onReschedule != null)
                  IconButton(
                    tooltip: 'Reprogramar turno',
                    onPressed: onReschedule,
                    icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                if (onCancel != null)
                  IconButton(
                    tooltip: 'Cancelar turno',
                    onPressed: onCancel,
                    icon: const Icon(
                      Icons.cancel_outlined,
                      size: 16,
                      color: AppColors.rose600,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RescheduleAppointmentDialog extends StatefulWidget {
  const _RescheduleAppointmentDialog({
    required this.viewModel,
    required this.appointment,
  });

  final AdminAppointmentsViewModel viewModel;
  final Appointment appointment;

  @override
  State<_RescheduleAppointmentDialog> createState() =>
      _RescheduleAppointmentDialogState();
}

class _RescheduleAppointmentDialogState
    extends State<_RescheduleAppointmentDialog> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _selectedDate;
  late String _selectedDoctorId;
  late final TextEditingController _timeController;
  late final TextEditingController _officeController;
  List<TimeSlot> _slots = const [];
  String? _selectedEndTime;
  String? _localError;

  @override
  void initState() {
    super.initState();
    final initialDt = widget.appointment.scheduledDateTime ?? DateTime.now();
    _selectedDate = DateTime(initialDt.year, initialDt.month, initialDt.day);
    final doctors = widget.viewModel.doctors;
    _selectedDoctorId =
        doctors.any((doc) => doc.id == widget.appointment.doctor.id)
        ? widget.appointment.doctor.id
        : (doctors.isNotEmpty
              ? doctors.first.id
              : widget.appointment.doctor.id);
    _timeController = TextEditingController(
      text: widget.viewModel.formatTimeLabel(widget.appointment),
    );
    _officeController = TextEditingController(
      text: widget.appointment.office.isNotEmpty
          ? widget.appointment.office
          : 'Consultorio 1',
    );
    _loadSlots();
  }

  @override
  void dispose() {
    _timeController.dispose();
    _officeController.dispose();
    super.dispose();
  }

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _loadSlots() async {
    final slots = await widget.viewModel.loadSlotsForReschedule(
      doctorId: _selectedDoctorId,
      isoDate: _isoDate(_selectedDate),
    );
    if (mounted) {
      setState(() => _slots = slots.where((s) => s.isAvailable).toList());
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(
        () => _selectedDate = DateTime(picked.year, picked.month, picked.day),
      );
      await _loadSlots();
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _localError = null);

    final doctors = widget.viewModel.doctors;
    final selectedDoctor = doctors
        .where((doc) => doc.id == _selectedDoctorId)
        .firstOrNull;
    final doctorName = selectedDoctor?.name ?? widget.appointment.doctor.name;
    final dateStr = _displayDate(_selectedDate);
    final timeStr = _timeController.text.trim();
    final officeStr = _officeController.text.trim();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar reprogramación'),
        content: Text(
          '¿Confirmás reprogramar el turno para el $dateStr a las $timeStr hs con $doctorName ($officeStr)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final success = await widget.viewModel.rescheduleAppointment(
      appointmentId: widget.appointment.id,
      date: _isoDate(_selectedDate),
      startTime: timeStr,
      endTime: _selectedEndTime,
      practitionerId: _selectedDoctorId,
      office: officeStr,
      specialty:
          selectedDoctor?.specialty ?? widget.appointment.doctor.specialty,
    );

    if (!mounted) return;
    if (success) {
      Navigator.pop(context, true);
    } else {
      final err =
          widget.viewModel.mutationErrorMessage ??
          'No se pudo reprogramar el turno.';
      setState(() => _localError = err);
      ToastHelper.showError(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctors = widget.viewModel.doctors;
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final isSaving =
            widget.viewModel.mutationStatus == LoadingStatus.loading;
        return AlertDialog(
          title: const Text('Reprogramar turno'),
          content: SizedBox(
            width: 480,
            child: FocusTraversalGroup(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        key: const Key('reschedule_doctor_dropdown'),
                        isExpanded: true,
                        initialValue:
                            doctors.any((doc) => doc.id == _selectedDoctorId)
                            ? _selectedDoctorId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Profesional',
                        ),
                        items: doctors
                            .map(
                              (doc) => DropdownMenuItem(
                                value: doc.id,
                                child: Text(
                                  doc.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (value) {
                                if (value != null) {
                                  setState(() => _selectedDoctorId = value);
                                  _loadSlots();
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('reschedule_date_button'),
                        onPressed: isSaving ? null : _pickDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text('Fecha: ${_displayDate(_selectedDate)}'),
                      ),
                      const SizedBox(height: 12),
                      if (_slots.isNotEmpty) ...[
                        const Text(
                          'Horarios disponibles:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.slate600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _slots
                              .map(
                                (slot) => ChoiceChip(
                                  label: Text(slot.startTime),
                                  selected:
                                      _timeController.text.trim() ==
                                      slot.startTime,
                                  onSelected: isSaving
                                      ? null
                                      : (_) {
                                          setState(() {
                                            _timeController.text =
                                                slot.startTime;
                                            _selectedEndTime =
                                                slot.endTime.isNotEmpty
                                                ? slot.endTime
                                                : null;
                                            if (slot.office.isNotEmpty) {
                                              _officeController.text =
                                                  slot.office;
                                            }
                                          });
                                        },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _timeController,
                        decoration: const InputDecoration(
                          labelText: 'Horario (HH:mm)',
                          hintText: 'Ej. 10:30',
                        ),
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(trimmed)) {
                            return 'Ingresa un horario válido (HH:mm).';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _officeController,
                        decoration: const InputDecoration(
                          labelText: 'Consultorio',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Ingresa el consultorio.'
                            : null,
                      ),
                      if (_localError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.rose50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.rose600.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            _localError!,
                            style: const TextStyle(
                              color: AppColors.rose600,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: isSaving ? null : _submit,
              child: Text(isSaving ? 'Guardando...' : 'Reprogramar'),
            ),
          ],
        );
      },
    );
  }
}

class _CounterBookingDialog extends StatefulWidget {
  const _CounterBookingDialog({required this.viewModel});

  final AdminAppointmentsViewModel viewModel;

  @override
  State<_CounterBookingDialog> createState() => _CounterBookingDialogState();
}

class _CounterBookingDialogState extends State<_CounterBookingDialog> {
  final _formKey = GlobalKey<FormState>();
  String? _patientId;
  String? _doctorId;
  late DateTime _selectedDate;
  final _timeController = TextEditingController(text: '09:00');
  final _reasonController = TextEditingController(text: 'Consulta Médica');
  String? _localError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().add(const Duration(days: 1));
    _selectedDate = DateTime(now.year, now.month, now.day);
    final patients = widget.viewModel.patients;
    final doctors = widget.viewModel.doctors;
    if (patients.isNotEmpty) _patientId = patients.first.id;
    if (doctors.isNotEmpty) _doctorId = doctors.first.id;
  }

  @override
  void dispose() {
    _timeController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  String _formattedDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} / ${d.month.toString().padLeft(2, '0')} / ${d.year}';

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final patientId = _patientId;
    final doctor = widget.viewModel.doctors
        .where((d) => d.id == _doctorId)
        .firstOrNull;
    if (patientId == null || doctor == null) return;

    setState(() => _localError = null);
    final dateTimeStr =
        '${_formattedDate(_selectedDate)} - ${_timeController.text.trim()} HS';

    final ok = await widget.viewModel.createCounterAppointment(
      doctor: doctor,
      dateTime: dateTimeStr,
      patientId: patientId,
      reason: _reasonController.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      final err =
          widget.viewModel.mutationErrorMessage ??
          'No se pudo agendar el turno.';
      setState(() => _localError = err);
      ToastHelper.showError(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patients = widget.viewModel.patients;
    final doctors = widget.viewModel.doctors;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final isSaving =
            widget.viewModel.mutationStatus == LoadingStatus.loading;
        return AlertDialog(
          title: const Text('Nuevo turno en mostrador'),
          content: SizedBox(
            width: 460,
            child: FocusTraversalGroup(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        key: const Key('counter_patient_dropdown'),
                        isExpanded: true,
                        initialValue: _patientId,
                        decoration: const InputDecoration(
                          labelText: 'Paciente',
                        ),
                        items: patients
                            .map(
                              (p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(
                                  '${p.name} (DNI ${p.dni})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (val) => setState(() => _patientId = val),
                        validator: (val) =>
                            val == null ? 'Selecciona un paciente.' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: const Key('counter_doctor_dropdown'),
                        isExpanded: true,
                        initialValue: _doctorId,
                        decoration: const InputDecoration(
                          labelText: 'Profesional',
                        ),
                        items: doctors
                            .map(
                              (d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(
                                  '${d.name} · ${d.specialty}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (val) => setState(() => _doctorId = val),
                        validator: (val) =>
                            val == null ? 'Selecciona un profesional.' : null,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: isSaving
                            ? null
                            : () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _selectedDate,
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now().add(
                                    const Duration(days: 365),
                                  ),
                                );
                                if (picked != null && mounted) {
                                  setState(
                                    () => _selectedDate = DateTime(
                                      picked.year,
                                      picked.month,
                                      picked.day,
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text('Fecha: ${_formattedDate(_selectedDate)}'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _timeController,
                        decoration: const InputDecoration(
                          labelText: 'Horario (HH:mm)',
                        ),
                        validator: (v) =>
                            RegExp(r'^\d{2}:\d{2}$').hasMatch(v?.trim() ?? '')
                            ? null
                            : 'Formato HH:mm requerido.',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _reasonController,
                        decoration: const InputDecoration(
                          labelText: 'Motivo de consulta',
                        ),
                      ),
                      if (_localError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _localError!,
                          style: const TextStyle(
                            color: AppColors.rose600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: isSaving ? null : _submit,
              child: Text(isSaving ? 'Guardando...' : 'Confirmar turno'),
            ),
          ],
        );
      },
    );
  }
}
