import 'package:flutter/material.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/clinical_encounter.dart';
import '../../../domain/models/doctor.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/view_models/connectivity_view_model.dart';
import '../../core/widgets/offline_banner.dart';
import '../view_models/clinical_encounter_view_model.dart';
import '../view_models/health_staff_home_view_model.dart';
import 'clinical_encounter_screen.dart';
import 'health_staff_agenda_calendar.dart';

/// Adaptive dashboard with the authenticated practitioner's schedule and patients.
class HealthStaffHomeScreen extends StatefulWidget {
  const HealthStaffHomeScreen({
    super.key,
    required this.viewModel,
    required this.encounterViewModel,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.onLogout,
    this.connectivityViewModel,
    this.appCapabilities,
  });

  final HealthStaffHomeViewModel viewModel;
  final ClinicalEncounterViewModel encounterViewModel;
  final String doctorId;
  final String doctorName;
  final String specialty;
  final Future<void> Function() onLogout;
  final ConnectivityViewModel? connectivityViewModel;
  final AppCapabilities? appCapabilities;

  @override
  State<HealthStaffHomeScreen> createState() => _HealthStaffHomeScreenState();
}

class _HealthStaffHomeScreenState extends State<HealthStaffHomeScreen> {
  int _selectedDestination = 0;
  late final ConnectivityViewModel _connectivityViewModel;
  bool _ownsConnectivityViewModel = false;
  late final AppLifecycleListener _lifecycleListener;
  late final TextEditingController _agendaSearchController;
  String _patientSearchQuery = '';
  String _encounterSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _agendaSearchController = TextEditingController(
      text: widget.viewModel.patientQuery,
    );
    _lifecycleListener = AppLifecycleListener(
      onResume: () =>
          widget.viewModel.load(doctorId: widget.doctorId, forceRefresh: true),
    );
    widget.viewModel.load(doctorId: widget.doctorId);
    widget.viewModel.startWatchingAppointments();
    widget.viewModel.startConnectivityMonitoring();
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
    widget.viewModel.stopConnectivityMonitoring();
    widget.viewModel.stopWatchingAppointments();
    _lifecycleListener.dispose();
    _agendaSearchController.dispose();
    if (_ownsConnectivityViewModel) {
      _connectivityViewModel.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HealthStaffHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.stopConnectivityMonitoring();
      widget.viewModel.startConnectivityMonitoring();
    }
    if (oldWidget.doctorId != widget.doctorId) {
      widget.viewModel.load(doctorId: widget.doctorId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isExpanded = screenWidth >= 600;
    final isWideLayout = screenWidth >= 1200;
    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: AppBar(
        toolbarHeight: isWideLayout ? 72 : null,
        elevation: isWideLayout ? 0 : null,
        title: Text(
          isWideLayout
              ? 'Clínica Vitalis · Portal profesional'
              : 'Clínica Vitalis',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: Text(
                widget.doctorName,
                style: const TextStyle(
                  color: AppColors.slate700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cuenta de ${widget.doctorName}',
            onPressed: _showAccount,
            icon: CircleAvatar(
              backgroundColor: AppColors.skybrand600,
              child: Text(
                widget.doctorName.trim().isEmpty
                    ? 'D'
                    : widget.doctorName.trim()[0].toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            ListenableBuilder(
              listenable: widget.viewModel,
              builder: (context, _) => OfflineBanner(
                viewModel: _connectivityViewModel,
                hasCachedData: widget.viewModel.hasCachedData,
                lastSyncMessage: widget.viewModel.lastSyncFormatted,
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  if (isExpanded) ...[
                    NavigationRail(
                      extended: isWideLayout,
                      minExtendedWidth: isWideLayout ? 200 : null,
                      selectedIndex: _selectedDestination,
                      onDestinationSelected: _selectDestination,
                      labelType: isWideLayout
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.today_outlined),
                          selectedIcon: Icon(Icons.today_rounded),
                          label: Text('Agenda'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.people_alt_outlined),
                          selectedIcon: Icon(Icons.people_alt_rounded),
                          label: Text('Pacientes'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.folder_shared_outlined),
                          selectedIcon: Icon(Icons.folder_shared_rounded),
                          label: Text('Encuentros'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.account_circle_outlined),
                          selectedIcon: Icon(Icons.account_circle_rounded),
                          label: Text('Cuenta'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        widget.viewModel,
                        widget.encounterViewModel,
                        _connectivityViewModel,
                      ]),
                      builder: (context, _) {
                        final content = switch (_selectedDestination) {
                          0 => _HealthStaffAgendaView(
                            viewModel: widget.viewModel,
                            doctorId: widget.doctorId,
                            doctorName: widget.doctorName,
                            specialty: widget.specialty,
                            searchController: _agendaSearchController,
                            onPickDate: _pickAgendaDate,
                            onOpenPatients: () =>
                                setState(() => _selectedDestination = 1),
                            onOpenEncounter: _openEncounter,
                            onViewEncounterSummary: _viewEncounterSummary,
                            onCancelAppointment: _handleCancelAppointment,
                          ),
                          1 => _HealthStaffPatientsView(
                            viewModel: widget.viewModel,
                            doctorId: widget.doctorId,
                            searchQuery: _patientSearchQuery,
                            onSearchChanged: (value) {
                              setState(() => _patientSearchQuery = value);
                              if (widget
                                      .viewModel
                                      .appointmentsAccessRestricted ||
                                  widget.viewModel.patientsScope ==
                                      HealthStaffPatientsScope.allDirectory) {
                                widget.viewModel.searchDirectoryPatients(value);
                              }
                            },
                            onClearSearch: () {
                              setState(() => _patientSearchQuery = '');
                              widget.viewModel.searchDirectoryPatients('');
                            },
                            walkInAppointmentFor: _walkInAppointmentFor,
                            onOpenEncounter: _openEncounter,
                          ),
                          _ => _HealthStaffEncountersView(
                            viewModel: widget.viewModel,
                            encounterViewModel: widget.encounterViewModel,
                            doctorId: widget.doctorId,
                            searchQuery: _encounterSearchQuery,
                            onSearchChanged: (value) =>
                                setState(() => _encounterSearchQuery = value),
                            onClearSearch: () =>
                                setState(() => _encounterSearchQuery = ''),
                            walkInAppointmentFor: _walkInAppointmentFor,
                            onOpenEncounter: _openEncounter,
                          ),
                        };
                        return isWideLayout
                            ? _WideWebContentContainer(child: content)
                            : content;
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isExpanded
          ? null
          : NavigationBar(
              selectedIndex: _selectedDestination,
              onDestinationSelected: _selectDestination,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.today_outlined),
                  selectedIcon: Icon(Icons.today_rounded),
                  label: 'Agenda',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_alt_outlined),
                  selectedIcon: Icon(Icons.people_alt_rounded),
                  label: 'Pacientes',
                ),
                NavigationDestination(
                  icon: Icon(Icons.folder_shared_outlined),
                  selectedIcon: Icon(Icons.folder_shared_rounded),
                  label: 'Encuentros',
                ),
                NavigationDestination(
                  icon: Icon(Icons.account_circle_outlined),
                  selectedIcon: Icon(Icons.account_circle_rounded),
                  label: 'Cuenta',
                ),
              ],
            ),
    );
  }

  void _selectDestination(int index) {
    if (index == 3) {
      _showAccount();
      return;
    }
    setState(() => _selectedDestination = index);
    if (index == 2) {
      widget.encounterViewModel.loadPractitionerEncounters(
        practitionerId: widget.doctorId,
      );
    }
  }

  Future<void> _showAccount() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cuenta profesional'),
        content: Text(
          'Sesión iniciada como ${widget.doctorName}.\n${widget.specialty}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Volver'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              widget.onLogout();
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }

  Appointment _walkInAppointmentFor(Patient patient) => Appointment(
    id: '',
    doctor: Doctor(
      id: widget.doctorId,
      name: widget.doctorName,
      specialty: widget.specialty,
      branch: 'Sede Central',
      photoUrl: '',
    ),
    patientId: patient.id,
    reason: 'Consulta médica',
    dateTime: '',
    office: 'Consultorio',
    branch: 'Sede Central',
    status: AppointmentStatus.booked,
  );

  Future<void> _openEncounter(Appointment appointment, Patient patient) async {
    final size = MediaQuery.sizeOf(context);
    final bool? encounterSaved;
    if (size.width < 600) {
      encounterSaved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.slate50,
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.96,
          child: ClinicalEncounterScreen(
            viewModel: widget.encounterViewModel,
            appointment: appointment,
            patient: patient,
            doctorId: widget.doctorId,
            doctorName: widget.doctorName,
            specialty: widget.specialty,
            connectivityViewModel: _connectivityViewModel,
          ),
        ),
      );
    } else {
      encounterSaved = await showDialog<bool>(
        context: context,
        builder: (_) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040, maxHeight: 850),
            child: ClinicalEncounterScreen(
              viewModel: widget.encounterViewModel,
              appointment: appointment,
              patient: patient,
              doctorId: widget.doctorId,
              doctorName: widget.doctorName,
              specialty: widget.specialty,
              connectivityViewModel: _connectivityViewModel,
            ),
          ),
        ),
      );
    }
    if (!mounted || encounterSaved != true) return;
    if (appointment.id.isNotEmpty) {
      widget.viewModel.updateAppointmentStatus(
        appointment,
        HealthAppointmentStatus.attended,
      );
    }
    ToastHelper.showSuccess(context, 'Encuentro registrado en esta sesión.');
  }

  Future<void> _viewEncounterSummary(
    Appointment appointment,
    Patient patient,
  ) async {
    await widget.encounterViewModel.loadContext(patientId: patient.id);
    if (!mounted) return;
    final encounters = widget.encounterViewModel.encountersForPatient(
      patient.id,
    );
    final encounter =
        encounters
            .where((item) => item.appointmentId == appointment.id)
            .firstOrNull ??
        encounters.firstOrNull;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Resumen de atención · ${patient.name}'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: encounter == null
              ? const Text(
                  'Este turno figura como atendido, pero no se encontró una evolución clínica registrada en la sesión.',
                )
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        encounter.reason.isEmpty
                            ? 'Consulta médica'
                            : encounter.reason,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.slate800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${encounter.doctorName} · ${encounter.specialty}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.slate500,
                        ),
                      ),
                      const Divider(height: 20),
                      Text(
                        'Signos vitales: ${encounter.vitals.bloodPressureFormatted} · '
                        '${encounter.vitals.weightFormatted} · '
                        '${encounter.vitals.temperatureFormatted}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.slate700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _SummarySoapLine(
                        'S · Subjetivo',
                        encounter.soap.subjective,
                      ),
                      _SummarySoapLine(
                        'O · Objetivo',
                        encounter.soap.objective,
                      ),
                      _SummarySoapLine(
                        'A · Apreciación',
                        encounter.soap.assessment,
                      ),
                      _SummarySoapLine('P · Plan', encounter.soap.plan),
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _openEncounter(appointment, patient);
            },
            icon: const Icon(Icons.note_add_outlined, size: 18),
            label: const Text('Nueva evolución'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAgendaDate() async {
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

  Future<void> _handleCancelAppointment(Appointment appointment) async {
    final patient = widget.viewModel.patientFor(appointment);
    final patientName = patient?.name ?? 'Paciente ${appointment.patientId}';
    final reason = await showDialog<String?>(
      context: context,
      builder: (_) => _CancelAppointmentDialog(
        patientName: patientName,
        appointmentDateTime: appointment.dateTime,
      ),
    );
    if (reason == null || !mounted) return;

    final trimmedReason = reason.trim();
    final cancelled = await widget.viewModel.cancelAppointment(
      appointment.id,
      cancellationReason: trimmedReason.isEmpty ? null : trimmedReason,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    if (cancelled) {
      ToastHelper.showSuccess(context, 'Turno cancelado correctamente.');
    } else {
      ToastHelper.showError(
        context,
        widget.viewModel.mutationErrorMessage ??
            'No se pudo cancelar el turno.',
      );
    }
  }
}

class _CancelAppointmentDialog extends StatefulWidget {
  const _CancelAppointmentDialog({
    required this.patientName,
    required this.appointmentDateTime,
  });

  final String patientName;
  final String appointmentDateTime;

  @override
  State<_CancelAppointmentDialog> createState() =>
      _CancelAppointmentDialogState();
}

class _CancelAppointmentDialogState extends State<_CancelAppointmentDialog> {
  final TextEditingController _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cancelar turno'),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Confirmás la cancelación del turno de ${widget.patientName} (${widget.appointmentDateTime})? Se notificará al paciente.',
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('cancellation_reason_field'),
              controller: _reasonController,
              maxLength: 500,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Motivo de cancelación (opcional)',
                hintText: 'Ej. Reprogramación por urgencia médica',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.rose600),
        onPressed: () => Navigator.pop(context, _reasonController.text),
        child: const Text('Confirmar cancelación'),
      ),
    ],
  );
}

class _WideWebContentContainer extends StatelessWidget {
  const _WideWebContentContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Center(
      child: SizedBox(
        width: constraints.maxWidth.clamp(0, 1440).toDouble(),
        height: double.infinity,
        child: child,
      ),
    ),
  );
}

class _HealthStaffAgendaView extends StatelessWidget {
  final HealthStaffHomeViewModel viewModel;
  final String doctorId;
  final String doctorName;
  final String specialty;
  final TextEditingController searchController;
  final VoidCallback onPickDate;
  final VoidCallback onOpenPatients;
  final Future<void> Function(Appointment appointment, Patient patient)
  onOpenEncounter;
  final Future<void> Function(Appointment appointment, Patient patient)
  onViewEncounterSummary;
  final Future<void> Function(Appointment appointment) onCancelAppointment;

  const _HealthStaffAgendaView({
    required this.viewModel,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.searchController,
    required this.onPickDate,
    required this.onOpenPatients,
    required this.onOpenEncounter,
    required this.onViewEncounterSummary,
    required this.onCancelAppointment,
  });

  @override
  Widget build(BuildContext context) {
    if (viewModel.status == LoadingStatus.loading ||
        viewModel.status == LoadingStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.status == LoadingStatus.error) {
      return _MessagePanel(
        message: viewModel.errorMessage ?? 'No se pudo cargar la agenda.',
        actionLabel: 'Reintentar',
        onAction: () => viewModel.load(doctorId: doctorId, forceRefresh: true),
      );
    }
    return RefreshIndicator(
      onRefresh: () => viewModel.load(doctorId: doctorId, forceRefresh: true),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width >= 1200 ? 1400 : 1120,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _WelcomeHeader(doctorName: doctorName, specialty: specialty),
                const SizedBox(height: 24),
                _SummaryCards(viewModel: viewModel),
                const SizedBox(height: 28),
                if (viewModel.appointmentsAccessRestricted) ...[
                  Text(
                    'Agenda de atención',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.slate800,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _RestrictedAgendaBanner(onOpenPatients: onOpenPatients),
                ] else
                  HealthStaffAgendaSection(
                    viewModel: viewModel,
                    doctorId: doctorId,
                    doctorName: doctorName,
                    specialty: specialty,
                    searchController: searchController,
                    onPickDate: onPickDate,
                    onOpenEncounter: onOpenEncounter,
                    onViewEncounterSummary: onViewEncounterSummary,
                    onCancelAppointment: onCancelAppointment,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthStaffPatientsView extends StatelessWidget {
  const _HealthStaffPatientsView({
    required this.viewModel,
    required this.doctorId,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.walkInAppointmentFor,
    required this.onOpenEncounter,
  });

  final HealthStaffHomeViewModel viewModel;
  final String doctorId;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final Appointment Function(Patient patient) walkInAppointmentFor;
  final Future<void> Function(Appointment appointment, Patient patient)
  onOpenEncounter;

  @override
  Widget build(BuildContext context) {
    if (viewModel.status == LoadingStatus.loading ||
        viewModel.status == LoadingStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.status == LoadingStatus.error) {
      return _MessagePanel(
        message: viewModel.errorMessage ?? 'No se pudo cargar la agenda.',
        actionLabel: 'Reintentar',
        onAction: () => viewModel.load(doctorId: doctorId, forceRefresh: true),
      );
    }
    final appointments = viewModel.appointments;
    final showAllPatients =
        viewModel.appointmentsAccessRestricted ||
        viewModel.patientsScope == HealthStaffPatientsScope.allDirectory;
    final basePatients = showAllPatients
        ? viewModel.directoryPatients
        : viewModel.patientsWithAppointments;
    final normalizedQuery = searchQuery.trim().toLowerCase();
    final patients =
        basePatients
            .where(
              (patient) =>
                  normalizedQuery.isEmpty ||
                  patient.name.toLowerCase().contains(normalizedQuery) ||
                  patient.dni.toLowerCase().contains(normalizedQuery),
            )
            .toList(growable: false)
          ..sort((first, second) => first.name.compareTo(second.name));
    final activeBookedByPatient = <String, Appointment>{};
    for (final appointment in appointments) {
      if (viewModel.backendStatusFor(appointment) == AppointmentStatus.booked &&
          !activeBookedByPatient.containsKey(appointment.patientId)) {
        activeBookedByPatient[appointment.patientId] = appointment;
      }
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                viewModel.appointmentsAccessRestricted
                    ? 'Pacientes registrados'
                    : showAllPatients
                    ? 'Padrón de pacientes'
                    : 'Pacientes asignados',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.slate800,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (!viewModel.appointmentsAccessRestricted)
                SegmentedButton<HealthStaffPatientsScope>(
                  segments: const [
                    ButtonSegment(
                      value: HealthStaffPatientsScope.withAppointments,
                      icon: Icon(Icons.event_available_outlined, size: 16),
                      label: Text('Con turno'),
                    ),
                    ButtonSegment(
                      value: HealthStaffPatientsScope.allDirectory,
                      icon: Icon(Icons.groups_outlined, size: 16),
                      label: Text('Todo el padrón'),
                    ),
                  ],
                  selected: {viewModel.patientsScope},
                  onSelectionChanged: (selection) {
                    if (selection.isEmpty) return;
                    final nextScope = selection.first;
                    viewModel.setPatientsScope(nextScope);
                    if (nextScope == HealthStaffPatientsScope.allDirectory &&
                        searchQuery.trim().isNotEmpty) {
                      viewModel.searchDirectoryPatients(searchQuery);
                    }
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            viewModel.appointmentsAccessRestricted
                ? 'La agenda del profesional está restringida en el servidor; puedes buscar y abrir fichas clínicas en consulta espontánea.'
                : showAllPatients
                ? 'Busca cualquier paciente del padrón e iniciá una consulta espontánea.'
                : 'Pacientes con turno asignado. Cambiá a "Todo el padrón" para iniciar una consulta espontánea.',
            style: const TextStyle(color: AppColors.slate500),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('patients_search_field'),
            decoration: InputDecoration(
              labelText: 'Buscar paciente',
              hintText: 'Nombre o DNI',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: onClearSearch,
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
            onChanged: onSearchChanged,
          ),
          if (viewModel.isSearchingDirectory) ...[
            const SizedBox(height: 6),
            const LinearProgressIndicator(minHeight: 2),
          ],
          const SizedBox(height: 12),
          Text(
            '${patients.length} pacientes',
            style: const TextStyle(
              color: AppColors.slate600,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: patients.isEmpty
                ? Center(
                    child: _MessagePanel(
                      message: basePatients.isEmpty
                          ? (showAllPatients
                                ? 'No hay pacientes registrados.'
                                : 'Todavía no hay pacientes asignados.')
                          : 'No hay pacientes que coincidan con la búsqueda.',
                      actionLabel: !showAllPatients
                          ? 'Buscar en todo el padrón'
                          : null,
                      onAction: !showAllPatients
                          ? () {
                              viewModel.setPatientsScope(
                                HealthStaffPatientsScope.allDirectory,
                              );
                              if (searchQuery.trim().isNotEmpty) {
                                viewModel.searchDirectoryPatients(searchQuery);
                              }
                            }
                          : null,
                    ),
                  )
                : ListView.builder(
                    itemCount: patients.length,
                    itemBuilder: (context, index) {
                      final patient = patients[index];
                      final bookedAppointment =
                          activeBookedByPatient[patient.id];
                      final isWalkIn = bookedAppointment == null;
                      final targetAppointment =
                          bookedAppointment ?? walkInAppointmentFor(patient);
                      return _PatientCard(
                        patient: patient,
                        appointment: bookedAppointment,
                        isWalkIn: isWalkIn,
                        onOpen: () =>
                            onOpenEncounter(targetAppointment, patient),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _HealthStaffEncountersView extends StatelessWidget {
  const _HealthStaffEncountersView({
    required this.viewModel,
    required this.encounterViewModel,
    required this.doctorId,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.walkInAppointmentFor,
    required this.onOpenEncounter,
  });

  final HealthStaffHomeViewModel viewModel;
  final ClinicalEncounterViewModel encounterViewModel;
  final String doctorId;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final Appointment Function(Patient patient) walkInAppointmentFor;
  final Future<void> Function(Appointment appointment, Patient patient)
  onOpenEncounter;

  @override
  Widget build(BuildContext context) {
    if (viewModel.status == LoadingStatus.loading ||
        viewModel.status == LoadingStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.status == LoadingStatus.error) {
      return _MessagePanel(
        message:
            viewModel.errorMessage ?? 'No se pudieron cargar los encuentros.',
        actionLabel: 'Reintentar',
        onAction: () => viewModel.load(doctorId: doctorId, forceRefresh: true),
      );
    }

    final patientById = <String, Patient>{
      for (final patient in viewModel.patients) patient.id: patient,
    };
    final encountersById = <String, ClinicalEncounter>{};
    for (final encounter in encounterViewModel.practitionerEncounters) {
      if (encounter.id.isNotEmpty) {
        encountersById[encounter.id] = encounter;
      }
    }
    for (final patient in viewModel.patients) {
      for (final encounter in encounterViewModel.encountersForPatient(
        patient.id,
      )) {
        if (encounter.id.isNotEmpty) {
          encountersById[encounter.id] = encounter;
        }
      }
    }

    if (encounterViewModel.directoryStatus == LoadingStatus.loading &&
        encountersById.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (encounterViewModel.directoryStatus == LoadingStatus.error &&
        encountersById.isEmpty) {
      return _MessagePanel(
        message:
            encounterViewModel.directoryErrorMessage ??
            'No se pudieron cargar los encuentros clínicos.',
        actionLabel: 'Reintentar',
        onAction: () => encounterViewModel.loadPractitionerEncounters(
          practitionerId: doctorId,
          forceRefresh: true,
        ),
      );
    }

    final groupedMap = <String, List<ClinicalEncounter>>{};
    for (final encounter in encountersById.values) {
      final pid = encounter.patientId ?? '';
      if (pid.isEmpty) continue;
      groupedMap.putIfAbsent(pid, () => []).add(encounter);
    }

    final query = searchQuery.trim().toLowerCase();
    final groups =
        groupedMap.entries
            .map((entry) {
              final pid = entry.key;
              final firstEncounter = entry.value.first;
              final patient =
                  patientById[pid] ??
                  Patient(
                    id: pid,
                    name: firstEncounter.patientName ?? 'Paciente $pid',
                    dni: firstEncounter.patientDni ?? '',
                    birthDate: '',
                    sex: '',
                    phone: '',
                    email: '',
                    address: '',
                    plan: '',
                    photoUrl: '',
                    metrics: const [],
                  );
              final encounters =
                  entry.value
                      .where(
                        (encounter) =>
                            query.isEmpty ||
                            patient.name.toLowerCase().contains(query) ||
                            patient.dni.toLowerCase().contains(query) ||
                            encounter.reason.toLowerCase().contains(query) ||
                            encounter.soap.assessment.toLowerCase().contains(
                              query,
                            ),
                      )
                      .toList(growable: false)
                    ..sort((a, b) => b.date.compareTo(a.date));
              return MapEntry(patient, encounters);
            })
            .where((group) => group.value.isNotEmpty)
            .toList(growable: false)
          ..sort((first, second) => first.key.name.compareTo(second.key.name));

    final encounterCount = groups.fold<int>(
      0,
      (total, group) => total + group.value.length,
    );

    return RefreshIndicator(
      onRefresh: () => encounterViewModel.loadPractitionerEncounters(
        practitionerId: doctorId,
        forceRefresh: true,
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Encuentros por paciente',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.slate800,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar encuentros',
                  onPressed: () =>
                      encounterViewModel.loadPractitionerEncounters(
                        practitionerId: doctorId,
                        forceRefresh: true,
                      ),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Consulta las atenciones registradas agrupadas por paciente.',
              style: TextStyle(color: AppColors.slate500),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('encounters_search_field'),
              decoration: InputDecoration(
                labelText: 'Buscar encuentros',
                hintText: 'Paciente, DNI o diagnóstico',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        onPressed: onClearSearch,
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
              onChanged: onSearchChanged,
            ),
            const SizedBox(height: 12),
            Text(
              '$encounterCount encuentros · ${groups.length} pacientes',
              style: const TextStyle(
                color: AppColors.slate600,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: groups.isEmpty
                  ? Center(
                      child: _MessagePanel(
                        message: query.isEmpty
                            ? 'Todavía no hay encuentros disponibles para mostrar.'
                            : 'No hay encuentros que coincidan con la búsqueda.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: groups.length,
                      itemBuilder: (context, index) {
                        final group = groups[index];
                        return _PatientEncountersCard(
                          patient: group.key,
                          encounters: group.value,
                          onStartWalkIn: () => onOpenEncounter(
                            walkInAppointmentFor(group.key),
                            group.key,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader({required this.doctorName, required this.specialty});

  final String doctorName;
  final String specialty;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [AppColors.skybrand600, AppColors.skybrand800],
      ),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(
      children: [
        const CircleAvatar(
          radius: 28,
          backgroundColor: Colors.white,
          child: Icon(
            Icons.medical_services_rounded,
            color: AppColors.skybrand700,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hola, $doctorName',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(specialty, style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 4),
              const Text(
                'Tu espacio de atención clínica',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.viewModel});

  final HealthStaffHomeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final totalLabel = viewModel.isTodaySelected
        ? 'Turnos de hoy'
        : viewModel.selectedDate != null
        ? 'Turnos del día'
        : 'Turnos asignados';
    final pendingLabel = viewModel.isTodaySelected
        ? 'Pendientes hoy'
        : viewModel.selectedDate != null
        ? 'Pendientes'
        : 'Confirmados / citados';
    final attendedLabel = viewModel.isTodaySelected
        ? 'Atendidos hoy'
        : 'Atendidos';

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 3 : 1;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _SummaryCard(
              width: width,
              label: totalLabel,
              value: viewModel.scopedTotalCount.toString(),
              icon: Icons.event_available_outlined,
              color: AppColors.skybrand600,
            ),
            _SummaryCard(
              width: width,
              label: pendingLabel,
              value: viewModel.scopedPendingCount.toString(),
              icon: Icons.hourglass_top_rounded,
              color: AppColors.amber700,
            ),
            _SummaryCard(
              width: width,
              label: attendedLabel,
              value: viewModel.scopedAttendedCount.toString(),
              icon: Icons.check_circle_outline_rounded,
              color: AppColors.emerald600,
            ),
          ],
        );
      },
    );
  }
}

class _SummarySoapLine extends StatelessWidget {
  const _SummarySoapLine(this.title, this.content);

  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    if (content.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.skybrand700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            content,
            style: const TextStyle(fontSize: 13, color: AppColors.slate700),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.slate200),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.slate800,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(label, style: const TextStyle(color: AppColors.slate500)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PatientEncountersCard extends StatelessWidget {
  const _PatientEncountersCard({
    required this.patient,
    required this.encounters,
    required this.onStartWalkIn,
  });

  final Patient patient;
  final List<ClinicalEncounter> encounters;
  final VoidCallback onStartWalkIn;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: AppColors.slate200),
      borderRadius: BorderRadius.circular(18),
    ),
    child: ExpansionTile(
      leading: const CircleAvatar(
        backgroundColor: AppColors.skybrand50,
        child: Icon(Icons.person_outline, color: AppColors.skybrand700),
      ),
      title: Text(
        patient.name,
        style: const TextStyle(
          color: AppColors.slate800,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        [
          if (patient.dni.isNotEmpty) 'DNI ${patient.dni}',
          '${encounters.length} ${encounters.length == 1 ? 'encuentro' : 'encuentros'}',
        ].join(' · '),
      ),
      children: [
        for (final encounter in encounters)
          ListTile(
            leading: const Icon(
              Icons.medical_information_outlined,
              color: AppColors.skybrand700,
            ),
            title: Text(
              encounter.reason.isEmpty ? 'Consulta médica' : encounter.reason,
            ),
            subtitle: Text(
              '${encounter.date.toLocal().day.toString().padLeft(2, '0')}/'
              '${encounter.date.toLocal().month.toString().padLeft(2, '0')}/'
              '${encounter.date.toLocal().year} · ${encounter.doctorName} · '
              '${encounter.specialty}\n'
              'Evaluación: ${encounter.soap.assessment}\n'
              'Presión: ${encounter.vitals.bloodPressureFormatted}',
            ),
            isThreeLine: true,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onStartWalkIn,
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Nueva evolución'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _PatientCard extends StatelessWidget {
  const _PatientCard({
    required this.patient,
    required this.appointment,
    required this.isWalkIn,
    required this.onOpen,
  });

  final Patient patient;
  final Appointment? appointment;
  final bool isWalkIn;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final age = patient.ageLabel();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.slate200),
        borderRadius: BorderRadius.circular(18),
      ),
      child: ListTile(
        onTap: onOpen,
        mouseCursor: onOpen != null ? SystemMouseCursors.click : null,
        minVerticalPadding: 12,
        leading: const CircleAvatar(
          backgroundColor: AppColors.skybrand50,
          child: Icon(Icons.person_outline, color: AppColors.skybrand700),
        ),
        title: Text(
          patient.name,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.slate800,
          ),
        ),
        subtitle: Text(
          [
            ?age,
            'DNI ${patient.dni}',
            isWalkIn
                ? 'Atención espontánea'
                : 'Turno: ${appointment?.dateTime ?? ''}',
          ].join(' · '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isWalkIn ? AppColors.amber50 : AppColors.skybrand50,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                isWalkIn ? 'Consulta espontánea' : 'Con turno',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isWalkIn ? AppColors.amber700 : AppColors.skybrand700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Abrir ficha de ${patient.name}',
              onPressed: onOpen,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _RestrictedAgendaBanner extends StatelessWidget {
  const _RestrictedAgendaBanner({required this.onOpenPatients});

  final VoidCallback onOpenPatients;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.slate200),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.skybrand50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.event_note_rounded,
                color: AppColors.skybrand600,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Agenda no disponible para este perfil',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'La visualización de turnos asignados requiere permisos adicionales. Podés consultar el padrón y registrar atenciones clínicas directamente desde Pacientes.',
          style: TextStyle(
            fontSize: 13,
            height: 1.45,
            color: AppColors.slate600,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: onOpenPatients,
          icon: const Icon(Icons.people_alt_outlined, size: 18),
          label: const Text('Ver pacientes'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.skybrand600,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    ),
  );
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}
