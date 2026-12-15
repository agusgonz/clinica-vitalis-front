import 'package:flutter/material.dart';

import '../../../domain/models/appointment.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../view_models/health_staff_home_view_model.dart';

/// Displays the practitioner's schedule with a default daily worklist,
/// hourly office grid, and weekly calendar view.
class HealthStaffAgendaSection extends StatelessWidget {
  const HealthStaffAgendaSection({
    super.key,
    required this.viewModel,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.searchController,
    required this.onPickDate,
    required this.onOpenEncounter,
    required this.onViewEncounterSummary,
    required this.onCancelAppointment,
  });

  final HealthStaffHomeViewModel viewModel;
  final String doctorId;
  final String doctorName;
  final String specialty;
  final TextEditingController searchController;
  final VoidCallback onPickDate;
  final Future<void> Function(Appointment appointment, Patient patient)
  onOpenEncounter;
  final Future<void> Function(Appointment appointment, Patient patient)
  onViewEncounterSummary;
  final Future<void> Function(Appointment appointment) onCancelAppointment;

  @override
  Widget build(BuildContext context) {
    final filtered = viewModel.filteredAppointments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StaffAgendaHeader(
          viewModel: viewModel,
          doctorId: doctorId,
          totalVisible: filtered.length,
        ),
        const SizedBox(height: 12),
        _StaffFiltersPanel(
          viewModel: viewModel,
          searchController: searchController,
          onPickDate: onPickDate,
        ),
        const SizedBox(height: 14),
        if (viewModel.viewMode == HealthStaffAgendaViewMode.weeklyCalendar)
          _StaffWeeklyCalendarView(
            viewModel: viewModel,
            onOpenEncounter: onOpenEncounter,
            onViewEncounterSummary: onViewEncounterSummary,
            onCancelAppointment: onCancelAppointment,
          )
        else if (filtered.isEmpty)
          _EmptyAgendaCard(viewModel: viewModel)
        else if (viewModel.viewMode == HealthStaffAgendaViewMode.dailyWorklist)
          _StaffDailyWorklistView(
            viewModel: viewModel,
            appointments: filtered,
            onOpenEncounter: onOpenEncounter,
            onViewEncounterSummary: onViewEncounterSummary,
            onCancelAppointment: onCancelAppointment,
          )
        else
          _StaffHourlyGridView(
            viewModel: viewModel,
            doctorName: doctorName,
            specialty: specialty,
            onOpenEncounter: onOpenEncounter,
            onViewEncounterSummary: onViewEncounterSummary,
            onCancelAppointment: onCancelAppointment,
          ),
      ],
    );
  }
}

class _EmptyAgendaCard extends StatelessWidget {
  const _EmptyAgendaCard({required this.viewModel});

  final HealthStaffHomeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final hasOtherAppointments =
        viewModel.selectedDate != null && viewModel.appointments.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          Icon(
            hasOtherAppointments
                ? Icons.event_available_outlined
                : Icons.calendar_today_outlined,
            size: 32,
            color: AppColors.slate400,
          ),
          const SizedBox(height: 10),
          Text(
            hasOtherAppointments
                ? 'No hay turnos programados para esta fecha.'
                : 'No hay turnos con este estado.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.slate600,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (hasOtherAppointments) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              key: const Key('view_all_appointments_button'),
              onPressed: () => viewModel.setDateFilter(null),
              icon: const Icon(Icons.date_range_rounded, size: 18),
              label: Text(
                'Ver todos los turnos (${viewModel.appointments.length})',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StaffAgendaHeader extends StatelessWidget {
  const _StaffAgendaHeader({
    required this.viewModel,
    required this.doctorId,
    required this.totalVisible,
  });

  final HealthStaffHomeViewModel viewModel;
  final String doctorId;
  final int totalVisible;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Agenda de atención',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.slate800,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.skybrand50,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$totalVisible ${totalVisible == 1 ? 'turno' : 'turnos'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.skybrand700,
                  ),
                ),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<HealthStaffAgendaViewMode>(
                  segments: const [
                    ButtonSegment(
                      value: HealthStaffAgendaViewMode.dailyWorklist,
                      icon: Icon(Icons.view_agenda_outlined, size: 16),
                      label: Text('Lista del día'),
                    ),
                    ButtonSegment(
                      value: HealthStaffAgendaViewMode.hourlyGrid,
                      icon: Icon(Icons.grid_view_rounded, size: 16),
                      label: Text('Grilla horaria'),
                    ),
                    ButtonSegment(
                      value: HealthStaffAgendaViewMode.weeklyCalendar,
                      icon: Icon(Icons.calendar_view_week_rounded, size: 16),
                      label: Text('Calendario semanal'),
                    ),
                  ],
                  selected: {viewModel.viewMode},
                  onSelectionChanged: (selection) {
                    if (selection.isNotEmpty) {
                      viewModel.setViewMode(selection.first);
                    }
                  },
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Actualizar agenda',
                  onPressed: () =>
                      viewModel.load(doctorId: doctorId, forceRefresh: true),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StaffFiltersPanel extends StatelessWidget {
  const _StaffFiltersPanel({
    required this.viewModel,
    required this.searchController,
    required this.onPickDate,
  });

  final HealthStaffHomeViewModel viewModel;
  final TextEditingController searchController;
  final VoidCallback onPickDate;

  String _formatDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd/$mm/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    const statuses = <AppointmentStatus?>[
      null,
      AppointmentStatus.booked,
      AppointmentStatus.attended,
      AppointmentStatus.cancelled,
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: TextField(
                  controller: searchController,
                  onChanged: viewModel.setPatientQuery,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Paciente',
                    hintText: 'Nombre, DNI o ID',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: viewModel.patientQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar paciente',
                            onPressed: () {
                              searchController.clear();
                              viewModel.setPatientQuery('');
                            },
                            icon: const Icon(Icons.close, size: 16),
                          ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Día anterior',
                onPressed: () => viewModel.shiftSelectedDate(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                visualDensity: VisualDensity.compact,
              ),
              ChoiceChip(
                key: const Key('staff_today_chip'),
                label: const Text('Hoy'),
                selected: viewModel.isTodaySelected,
                onSelected: (_) => viewModel.selectToday(),
              ),
              InputChip(
                key: const Key('staff_date_filter_chip'),
                avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  viewModel.selectedDate == null
                      ? 'Elegir fecha'
                      : _formatDate(viewModel.selectedDate!),
                ),
                onPressed: onPickDate,
                onDeleted: viewModel.selectedDate == null
                    ? null
                    : () => viewModel.setDateFilter(null),
              ),
              IconButton(
                tooltip: 'Día siguiente',
                onPressed: () => viewModel.shiftSelectedDate(1),
                icon: const Icon(Icons.chevron_right_rounded),
                visualDensity: VisualDensity.compact,
              ),
              ChoiceChip(
                key: const Key('staff_all_dates_chip'),
                label: const Text('Todas las fechas'),
                selected: viewModel.selectedDate == null,
                onSelected: (_) => viewModel.setDateFilter(null),
              ),
              if (viewModel.hasActiveFilters)
                TextButton.icon(
                  onPressed: () {
                    searchController.clear();
                    viewModel.clearFilters();
                  },
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                  label: const Text('Limpiar filtros'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: statuses.map((status) {
                final label = switch (status) {
                  null => 'Todos',
                  AppointmentStatus.booked => 'Reservado / Citado',
                  AppointmentStatus.attended => 'Atendido',
                  AppointmentStatus.cancelled => 'Cancelado',
                };
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(label),
                    selected: viewModel.selectedAppointmentStatus == status,
                    onSelected: (_) =>
                        viewModel.filterByAppointmentStatus(status),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _StaffDailyWorklistView extends StatelessWidget {
  const _StaffDailyWorklistView({
    required this.viewModel,
    required this.appointments,
    required this.onOpenEncounter,
    required this.onViewEncounterSummary,
    required this.onCancelAppointment,
  });

  final HealthStaffHomeViewModel viewModel;
  final List<Appointment> appointments;
  final Future<void> Function(Appointment appointment, Patient patient)
  onOpenEncounter;
  final Future<void> Function(Appointment appointment, Patient patient)
  onViewEncounterSummary;
  final Future<void> Function(Appointment appointment) onCancelAppointment;

  @override
  Widget build(BuildContext context) {
    final nextAppointment = viewModel.nextBookedAppointment;
    final nextPatient = nextAppointment == null
        ? null
        : viewModel.patientFor(nextAppointment);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (nextAppointment != null && nextPatient != null) ...[
          _NextPatientSpotlightCard(
            appointment: nextAppointment,
            patient: nextPatient,
            status: viewModel.statusFor(nextAppointment),
            timeLabel: viewModel.formatTimeLabel(nextAppointment),
            onStartConsultation: () =>
                onOpenEncounter(nextAppointment, nextPatient),
          ),
          const SizedBox(height: 14),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Column(
            children: [
              for (var i = 0; i < appointments.length; i++) ...[
                _DailyWorklistRow(
                  appointment: appointments[i],
                  patient: viewModel.patientFor(appointments[i]),
                  status: viewModel.statusFor(appointments[i]),
                  timeLabel: viewModel.formatTimeLabel(appointments[i]),
                  showDateSubtitle: viewModel.selectedDate == null,
                  isMutating: viewModel.mutationStatus == LoadingStatus.loading,
                  onStatusChanged: (status) => viewModel
                      .updateAppointmentStatus(appointments[i], status),
                  onOpenEncounter: () {
                    final patient = viewModel.patientFor(appointments[i]);
                    if (patient != null) {
                      onOpenEncounter(appointments[i], patient);
                    }
                  },
                  onViewSummary: () {
                    final patient = viewModel.patientFor(appointments[i]);
                    if (patient != null) {
                      onViewEncounterSummary(appointments[i], patient);
                    }
                  },
                  onCancel: appointments[i].status == AppointmentStatus.booked
                      ? () => onCancelAppointment(appointments[i])
                      : null,
                ),
                if (i < appointments.length - 1)
                  const Divider(height: 16, color: AppColors.slate200),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _NextPatientSpotlightCard extends StatelessWidget {
  const _NextPatientSpotlightCard({
    required this.appointment,
    required this.patient,
    required this.status,
    required this.timeLabel,
    required this.onStartConsultation,
  });

  final Appointment appointment;
  final Patient patient;
  final HealthAppointmentStatus status;
  final String timeLabel;
  final VoidCallback onStartConsultation;

  @override
  Widget build(BuildContext context) {
    final isInConsultation = status == HealthAppointmentStatus.inConsultation;
    final age = patient.ageLabel();

    return Container(
      key: const Key('next_patient_spotlight'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.skybrand50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.skybrand200),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.skybrand600,
                child: Text(
                  patient.name.trim().isEmpty
                      ? 'P'
                      : patient.name.trim()[0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isInConsultation
                          ? 'EN CONSULTA ACTUAL'
                          : 'SIGUIENTE EN AGENDA · $timeLabel',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: AppColors.skybrand700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patient.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.slate800,
                      ),
                    ),
                    Text(
                      [
                        ?age,
                        'DNI ${patient.dni}',
                        if (appointment.office.isNotEmpty) appointment.office,
                        if (appointment.reason.isNotEmpty) appointment.reason,
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          FilledButton.icon(
            onPressed: onStartConsultation,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              isInConsultation ? 'Continuar ficha' : 'Iniciar consulta',
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyWorklistRow extends StatelessWidget {
  const _DailyWorklistRow({
    required this.appointment,
    required this.patient,
    required this.status,
    required this.timeLabel,
    required this.showDateSubtitle,
    required this.isMutating,
    required this.onStatusChanged,
    required this.onOpenEncounter,
    required this.onViewSummary,
    this.onCancel,
  });

  final Appointment appointment;
  final Patient? patient;
  final HealthAppointmentStatus status;
  final String timeLabel;
  final bool showDateSubtitle;
  final bool isMutating;
  final ValueChanged<HealthAppointmentStatus> onStatusChanged;
  final VoidCallback onOpenEncounter;
  final VoidCallback onViewSummary;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final (bgColor, textColor) = switch (status) {
      HealthAppointmentStatus.cited ||
      HealthAppointmentStatus.waiting ||
      HealthAppointmentStatus.inConsultation => (
        AppColors.emerald50,
        AppColors.emerald600,
      ),
      HealthAppointmentStatus.attended => (
        AppColors.skybrand50,
        AppColors.skybrand700,
      ),
      HealthAppointmentStatus.cancelled => (
        AppColors.rose50,
        AppColors.rose600,
      ),
    };

    final statusLabel = switch (status) {
      HealthAppointmentStatus.cited => 'Citado',
      HealthAppointmentStatus.waiting => 'En espera',
      HealthAppointmentStatus.inConsultation => 'En consulta',
      HealthAppointmentStatus.attended => 'Atendido',
      HealthAppointmentStatus.cancelled => 'Cancelado',
    };

    final patientDisplay = patient?.name ?? 'Paciente ${appointment.patientId}';
    final age = patient?.ageLabel();
    final dt = appointment.scheduledDateTime;
    final shortDate = dt == null
        ? null
        : '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}';

    final statusChip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            statusLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          if (appointment.status == AppointmentStatus.booked) ...[
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 15, color: textColor),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 68,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      timeLabel,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.slate800,
                      ),
                    ),
                    if (showDateSubtitle && shortDate != null)
                      Text(
                        shortDate,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.slate500,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          patientDisplay,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.slate800,
                          ),
                        ),
                        if (appointment.status == AppointmentStatus.booked)
                          PopupMenuButton<HealthAppointmentStatus>(
                            tooltip: 'Cambiar estado en sala',
                            initialValue: status,
                            onSelected: onStatusChanged,
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: HealthAppointmentStatus.cited,
                                child: Text('Citado'),
                              ),
                              PopupMenuItem(
                                value: HealthAppointmentStatus.waiting,
                                child: Text('En espera'),
                              ),
                              PopupMenuItem(
                                value: HealthAppointmentStatus.inConsultation,
                                child: Text('En consulta'),
                              ),
                            ],
                            child: statusChip,
                          )
                        else
                          statusChip,
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        ?age,
                        if (patient != null) 'DNI ${patient!.dni}',
                        if (appointment.office.isNotEmpty) appointment.office,
                        if (appointment.reason.isNotEmpty) appointment.reason,
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (appointment.status == AppointmentStatus.attended)
                OutlinedButton.icon(
                  onPressed: patient == null ? null : onViewSummary,
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('Ver resumen'),
                )
              else if (appointment.status == AppointmentStatus.booked) ...[
                FilledButton.tonalIcon(
                  onPressed: patient == null ? null : onOpenEncounter,
                  icon: const Icon(Icons.assignment_outlined, size: 16),
                  label: const Text('Abrir ficha'),
                ),
                if (onCancel != null) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Cancelar turno',
                    onPressed: isMutating ? null : onCancel,
                    icon: const Icon(
                      Icons.cancel_outlined,
                      size: 20,
                      color: AppColors.rose600,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StaffHourlyGridView extends StatelessWidget {
  const _StaffHourlyGridView({
    required this.viewModel,
    required this.doctorName,
    required this.specialty,
    required this.onOpenEncounter,
    required this.onViewEncounterSummary,
    required this.onCancelAppointment,
  });

  final HealthStaffHomeViewModel viewModel;
  final String doctorName;
  final String specialty;
  final Future<void> Function(Appointment appointment, Patient patient)
  onOpenEncounter;
  final Future<void> Function(Appointment appointment, Patient patient)
  onViewEncounterSummary;
  final Future<void> Function(Appointment appointment) onCancelAppointment;

  @override
  Widget build(BuildContext context) {
    final columns = viewModel.gridOfficeColumns;
    final rows = viewModel.gridTimeRows;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.slate200),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 420),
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
                    (office) => Container(
                      width: 280,
                      margin: const EdgeInsets.only(left: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.slate50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            office,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.slate800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$doctorName · $specialty',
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
                      ...columns.map((office) {
                        final cellAppointments = viewModel.appointmentsForCell(
                          timeRow,
                          office,
                        );
                        return Container(
                          width: 280,
                          margin: const EdgeInsets.only(left: 10),
                          constraints: const BoxConstraints(minHeight: 74),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: cellAppointments.isEmpty
                                ? AppColors.slate50.withValues(alpha: 0.6)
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
                                  children: cellAppointments.map((appointment) {
                                    final patient = viewModel.patientFor(
                                      appointment,
                                    );
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: _StaffMonitorAppointmentCard(
                                        appointment: appointment,
                                        patient: patient,
                                        status: viewModel.statusFor(
                                          appointment,
                                        ),
                                        timeLabel: timeRow,
                                        isMutating:
                                            viewModel.mutationStatus ==
                                            LoadingStatus.loading,
                                        onStatusChanged: (status) =>
                                            viewModel.updateAppointmentStatus(
                                              appointment,
                                              status,
                                            ),
                                        onOpenEncounter: patient == null
                                            ? null
                                            : () => onOpenEncounter(
                                                appointment,
                                                patient,
                                              ),
                                        onViewSummary: patient == null
                                            ? null
                                            : () => onViewEncounterSummary(
                                                appointment,
                                                patient,
                                              ),
                                        onCancel:
                                            appointment.status ==
                                                AppointmentStatus.booked
                                            ? () => onCancelAppointment(
                                                appointment,
                                              )
                                            : null,
                                      ),
                                    );
                                  }).toList(),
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

class _StaffWeeklyCalendarView extends StatelessWidget {
  const _StaffWeeklyCalendarView({
    required this.viewModel,
    required this.onOpenEncounter,
    required this.onViewEncounterSummary,
    required this.onCancelAppointment,
  });

  final HealthStaffHomeViewModel viewModel;
  final Future<void> Function(Appointment appointment, Patient patient)
  onOpenEncounter;
  final Future<void> Function(Appointment appointment, Patient patient)
  onViewEncounterSummary;
  final Future<void> Function(Appointment appointment) onCancelAppointment;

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

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = constraints.maxWidth < 260
                  ? constraints.maxWidth
                  : 260.0;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: days.map((day) {
                  final dayAppointments = viewModel.appointmentsForDay(day);
                  final weekdayLabel = _weekdayNames[day.weekday - 1];
                  return Container(
                    width: cardWidth,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.slate50,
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
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.skybrand50,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${dayAppointments.length}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.skybrand700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(color: AppColors.slate200),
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
                          ...dayAppointments.map((appointment) {
                            final patient = viewModel.patientFor(appointment);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _StaffMonitorAppointmentCard(
                                appointment: appointment,
                                patient: patient,
                                status: viewModel.statusFor(appointment),
                                timeLabel: viewModel.formatTimeLabel(
                                  appointment,
                                ),
                                isMutating:
                                    viewModel.mutationStatus ==
                                    LoadingStatus.loading,
                                onStatusChanged: (status) =>
                                    viewModel.updateAppointmentStatus(
                                      appointment,
                                      status,
                                    ),
                                onOpenEncounter: patient == null
                                    ? null
                                    : () =>
                                          onOpenEncounter(appointment, patient),
                                onViewSummary: patient == null
                                    ? null
                                    : () => onViewEncounterSummary(
                                        appointment,
                                        patient,
                                      ),
                                onCancel:
                                    appointment.status ==
                                        AppointmentStatus.booked
                                    ? () => onCancelAppointment(appointment)
                                    : null,
                              ),
                            );
                          }),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StaffMonitorAppointmentCard extends StatelessWidget {
  const _StaffMonitorAppointmentCard({
    required this.appointment,
    required this.patient,
    required this.status,
    required this.timeLabel,
    required this.isMutating,
    required this.onStatusChanged,
    this.onOpenEncounter,
    this.onViewSummary,
    this.onCancel,
  });

  final Appointment appointment;
  final Patient? patient;
  final HealthAppointmentStatus status;
  final String timeLabel;
  final bool isMutating;
  final ValueChanged<HealthAppointmentStatus> onStatusChanged;
  final VoidCallback? onOpenEncounter;
  final VoidCallback? onViewSummary;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final (bgColor, textColor) = switch (status) {
      HealthAppointmentStatus.cited ||
      HealthAppointmentStatus.waiting ||
      HealthAppointmentStatus.inConsultation => (
        AppColors.emerald50,
        AppColors.emerald600,
      ),
      HealthAppointmentStatus.attended => (
        AppColors.skybrand50,
        AppColors.skybrand700,
      ),
      HealthAppointmentStatus.cancelled => (
        AppColors.rose50,
        AppColors.rose600,
      ),
    };

    final statusLabel = switch (status) {
      HealthAppointmentStatus.cited => 'Citado',
      HealthAppointmentStatus.waiting => 'En espera',
      HealthAppointmentStatus.inConsultation => 'En consulta',
      HealthAppointmentStatus.attended => 'Atendido',
      HealthAppointmentStatus.cancelled => 'Cancelado',
    };

    final patientDisplay = patient?.name ?? 'Paciente ${appointment.patientId}';
    final statusBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            statusLabel,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          if (appointment.status == AppointmentStatus.booked) ...[
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 14, color: textColor),
          ],
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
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
              if (appointment.status == AppointmentStatus.booked)
                PopupMenuButton<HealthAppointmentStatus>(
                  tooltip: 'Cambiar estado en sala',
                  initialValue: status,
                  onSelected: onStatusChanged,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: HealthAppointmentStatus.cited,
                      child: Text('Citado'),
                    ),
                    PopupMenuItem(
                      value: HealthAppointmentStatus.waiting,
                      child: Text('En espera'),
                    ),
                    PopupMenuItem(
                      value: HealthAppointmentStatus.inConsultation,
                      child: Text('En consulta'),
                    ),
                  ],
                  child: statusBadge,
                )
              else
                statusBadge,
            ],
          ),
          const SizedBox(height: 6),
          Text(
            patientDisplay,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.slate800,
            ),
          ),
          if (appointment.office.isNotEmpty)
            Text(
              appointment.office,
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
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: appointment.status == AppointmentStatus.attended
                    ? OutlinedButton.icon(
                        onPressed: onViewSummary,
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: const Text(
                          'Ver resumen',
                          style: TextStyle(fontSize: 11),
                        ),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                        ),
                      )
                    : OutlinedButton.icon(
                        onPressed: onOpenEncounter,
                        icon: const Icon(Icons.assignment_outlined, size: 15),
                        label: const Text(
                          'Abrir ficha',
                          style: TextStyle(fontSize: 11),
                        ),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                        ),
                      ),
              ),
              if (onCancel != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Cancelar turno',
                  onPressed: isMutating ? null : onCancel,
                  icon: const Icon(
                    Icons.cancel_outlined,
                    size: 18,
                    color: AppColors.rose600,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  padding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
