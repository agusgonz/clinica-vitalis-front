import 'package:flutter/material.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/patient.dart';
import '../../appointments/view_models/appointment_view_model.dart';
import '../../appointments/widgets/appointment_modal.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/view_models/connectivity_view_model.dart';
import '../../core/widgets/offline_banner.dart';
import '../../doctors/view_models/doctor_directory_view_model.dart';
import '../../doctors/view_models/doctor_schedule_view_model.dart';
import '../../doctors/widgets/doctor_directory_modal.dart';
import '../../doctors/widgets/doctor_schedule_modal.dart';
import '../../patients/view_models/patient_registry_view_model.dart';
import '../../patients/widgets/patient_registry_modal.dart';
import '../view_models/admin_appointments_view_model.dart';
import '../view_models/admin_home_view_model.dart';
import 'admin_appointments_screen.dart';

/// Responsive operational dashboard for administrative staff.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({
    super.key,
    required this.viewModel,
    required this.patientRegistryViewModel,
    required this.doctorDirectoryViewModel,
    required this.doctorScheduleViewModel,
    required this.appointmentViewModel,
    required this.userName,
    required this.onLogout,
    this.adminAppointmentsViewModel,
    this.connectivityViewModel,
    this.appCapabilities,
  });

  final AdminHomeViewModel viewModel;
  final AdminAppointmentsViewModel? adminAppointmentsViewModel;
  final PatientRegistryViewModel patientRegistryViewModel;
  final DoctorDirectoryViewModel doctorDirectoryViewModel;
  final DoctorScheduleViewModel doctorScheduleViewModel;
  final AppointmentViewModel appointmentViewModel;
  final String userName;
  final Future<void> Function() onLogout;
  final ConnectivityViewModel? connectivityViewModel;
  final AppCapabilities? appCapabilities;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _selectedNavIndex = 0;
  late final ConnectivityViewModel _connectivityViewModel;
  bool _ownsConnectivityViewModel = false;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel.status == LoadingStatus.initial) {
      widget.viewModel.load();
    }
    widget.viewModel.startConnectivityMonitoring();
    if (widget.connectivityViewModel != null) {
      _connectivityViewModel = widget.connectivityViewModel!;
    } else {
      _ownsConnectivityViewModel = true;
      _connectivityViewModel = ConnectivityViewModel(
        capabilities: widget.appCapabilities ?? AppCapabilities(),
      );
    }
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        widget.viewModel.load(forceRefresh: true);
        widget.appointmentViewModel.load();
        widget.doctorScheduleViewModel.load();
      },
    );
  }

  @override
  void didUpdateWidget(covariant AdminHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.stopConnectivityMonitoring();
      widget.viewModel.startConnectivityMonitoring();
    }
  }

  @override
  void dispose() {
    widget.viewModel.stopConnectivityMonitoring();
    _lifecycleListener.dispose();
    if (_ownsConnectivityViewModel) {
      _connectivityViewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _showFullScreenModule(
    Widget child, {
    required int navigationIndex,
  }) async {
    setState(() => _selectedNavIndex = navigationIndex);
    await showDialog<void>(
      context: context,
      builder: (context) =>
          Dialog.fullscreen(backgroundColor: Colors.transparent, child: child),
    );
    if (mounted) setState(() => _selectedNavIndex = 0);
  }

  Future<void> _selectNavigationDestination(int index) async {
    setState(() => _selectedNavIndex = index);
    switch (index) {
      case 0:
        break;
      case 1:
        await _showFullScreenModule(
          PatientRegistryModal(viewModel: widget.patientRegistryViewModel),
          navigationIndex: index,
        );
      case 2:
        await _showFullScreenModule(
          DoctorDirectoryModal(
            viewModel: widget.doctorDirectoryViewModel,
            canPerformMutations: _connectivityViewModel.canPerformMutations,
          ),
          navigationIndex: index,
        );
      case 3:
        _showAppointments();
      case 4:
        await _showAccount();
    }
  }

  Future<void> _showAccount() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cuenta administrativa'),
        content: Text('Sesión iniciada como ${widget.userName}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver'),
          ),
          FilledButton.tonal(
            onPressed: () {
              Navigator.pop(context);
              widget.onLogout();
            },
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (mounted) setState(() => _selectedNavIndex = 0);
  }

  Future<void> _openBookingForPatient() async {
    if (widget.patientRegistryViewModel.status != LoadingStatus.success) {
      await widget.patientRegistryViewModel.load();
    }
    if (!mounted) return;

    final patients = widget.patientRegistryViewModel.filteredPatients;
    if (patients.isEmpty) {
      ToastHelper.showWarning(
        context,
        'No hay pacientes disponibles para agendar.',
      );
      return;
    }

    final patient = await showDialog<Patient>(
      context: context,
      builder: (context) => _PatientSelectionDialog(patients: patients),
    );
    if (patient == null || !mounted) return;

    setState(() => _selectedNavIndex = 3);
    if (widget.appointmentViewModel.status != LoadingStatus.success) {
      await widget.appointmentViewModel.load();
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AppointmentModal(
        appCapabilities: widget.appCapabilities,
        viewModel: widget.appointmentViewModel,
        patientId: patient.id,
        patientName: patient.name,
      ),
    );
    if (!mounted) return;

    setState(() => _selectedNavIndex = 0);
    await widget.viewModel.load(forceRefresh: true);
    await widget.adminAppointmentsViewModel?.load(forceRefresh: true);
  }

  void _showAppointments() {
    final monitorVm = widget.adminAppointmentsViewModel;
    if (monitorVm != null) {
      _showFullScreenModule(
        AdminAppointmentsScreen(
          viewModel: monitorVm,
          canPerformMutations: _connectivityViewModel.canPerformMutations,
          onCreateCounterAppointment: _openBookingForPatient,
        ),
        navigationIndex: 3,
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => _AppointmentsAgendaDialog(
        appointments: widget.viewModel.appointments,
        canBook: _connectivityViewModel.canPerformMutations,
        onBook: _openBookingForPatient,
      ),
    ).then((_) {
      if (mounted) setState(() => _selectedNavIndex = 0);
    });
  }

  @override
  Widget build(BuildContext context) {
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
                selectedIndex: _selectedNavIndex,
                onDestinationSelected: _selectNavigationDestination,
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: Text('Inicio'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.groups_outlined),
                    selectedIcon: Icon(Icons.groups_rounded),
                    label: Text('Pacientes'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.medical_services_outlined),
                    selectedIcon: Icon(Icons.medical_services_rounded),
                    label: Text('Profesionales'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.event_note_outlined),
                    selectedIcon: Icon(Icons.event_available_rounded),
                    label: Text('Turnos'),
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
                  _connectivityViewModel,
                ]),
                builder: (context, _) => Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isWideLayout ? 1480 : 1240,
                    ),
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            isWideLayout ? 36 : 20,
                            isWideLayout ? 32 : 20,
                            isWideLayout ? 36 : 20,
                            28,
                          ),
                          sliver: SliverList(
                            delegate: SliverChildListDelegate([
                              OfflineBanner(
                                viewModel: _connectivityViewModel,
                                hasCachedData: widget.viewModel.hasCachedData,
                                lastSyncMessage:
                                    widget.viewModel.lastSyncFormatted,
                              ),
                              const SizedBox(height: 16),
                              _AdminHeader(
                                userName: widget.userName,
                                onLogout: widget.onLogout,
                                onRefresh: () =>
                                    widget.viewModel.load(forceRefresh: true),
                              ),
                              const SizedBox(height: 28),
                              const Text(
                                'Panel operativo',
                                style: TextStyle(
                                  color: AppColors.slate800,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Gestioná pacientes, profesionales y turnos de la clínica.',
                                style: TextStyle(
                                  color: AppColors.slate500,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 22),
                              _AdminSummarySection(viewModel: widget.viewModel),
                              const SizedBox(height: 30),
                              const Text(
                                'Accesos de gestión',
                                style: TextStyle(
                                  color: AppColors.slate800,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 14),
                              _AdminActionsSection(
                                canMutate:
                                    _connectivityViewModel.canPerformMutations,
                                onOpenPatients: () => _showFullScreenModule(
                                  PatientRegistryModal(
                                    viewModel: widget.patientRegistryViewModel,
                                  ),
                                  navigationIndex: 1,
                                ),
                                onOpenDoctors: () => _showFullScreenModule(
                                  DoctorDirectoryModal(
                                    viewModel: widget.doctorDirectoryViewModel,
                                    canPerformMutations: _connectivityViewModel
                                        .canPerformMutations,
                                  ),
                                  navigationIndex: 2,
                                ),
                                onOpenSchedules: () => _showFullScreenModule(
                                  DoctorScheduleModal(
                                    viewModel: widget.doctorScheduleViewModel,
                                  ),
                                  navigationIndex: 2,
                                ),
                                onOpenAppointments: _showAppointments,
                              ),
                              const SizedBox(height: 30),
                              _RecentAppointments(
                                appointments: widget.viewModel.appointments,
                                onSeeAll: _showAppointments,
                              ),
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isExpanded
          ? null
          : NavigationBar(
              selectedIndex: _selectedNavIndex,
              onDestinationSelected: _selectNavigationDestination,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Inicio',
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups_rounded),
                  label: 'Pacientes',
                ),
                NavigationDestination(
                  icon: Icon(Icons.medical_services_outlined),
                  selectedIcon: Icon(Icons.medical_services_rounded),
                  label: 'Profesionales',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_note_outlined),
                  selectedIcon: Icon(Icons.event_available_rounded),
                  label: 'Turnos',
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
}

class _AdminSummarySection extends StatelessWidget {
  const _AdminSummarySection({required this.viewModel});

  final AdminHomeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    switch (viewModel.status) {
      case LoadingStatus.initial:
      case LoadingStatus.loading:
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: CircularProgressIndicator(),
          ),
        );
      case LoadingStatus.error:
        return _ErrorPanel(
          message: viewModel.errorMessage ?? 'No se pudo cargar el resumen.',
          onRetry: () => viewModel.load(forceRefresh: true),
        );
      case LoadingStatus.success:
        return LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 560
                ? 2
                : 1;
            final cardWidth =
                (constraints.maxWidth - ((columns - 1) * 14)) / columns;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _MetricCard(
                  width: cardWidth,
                  label: 'Pacientes registrados',
                  value: viewModel.patients.length.toString(),
                  icon: Icons.groups_2_outlined,
                  color: AppColors.skybrand600,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Profesionales activos',
                  value: viewModel.activeDoctorsCount.toString(),
                  icon: Icons.medical_services_outlined,
                  color: AppColors.emerald600,
                ),
                _MetricCard(
                  width: cardWidth,
                  label: 'Turnos confirmados',
                  value: viewModel.pendingAppointmentsCount.toString(),
                  icon: Icons.event_available_outlined,
                  color: AppColors.skybrand700,
                ),
              ],
            );
          },
        );
    }
  }
}

class _AdminActionsSection extends StatelessWidget {
  const _AdminActionsSection({
    required this.canMutate,
    required this.onOpenPatients,
    required this.onOpenDoctors,
    required this.onOpenSchedules,
    required this.onOpenAppointments,
  });

  final bool canMutate;
  final VoidCallback onOpenPatients;
  final VoidCallback onOpenDoctors;
  final VoidCallback onOpenSchedules;
  final VoidCallback onOpenAppointments;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 560
            ? 2
            : 1;
        final cardWidth =
            (constraints.maxWidth - ((columns - 1) * 14)) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            _ActionCard(
              width: cardWidth,
              icon: Icons.person_search_outlined,
              title: 'Padrón de pacientes',
              description: 'Buscar y registrar pacientes',
              onTap: !canMutate ? null : onOpenPatients,
            ),
            _ActionCard(
              width: cardWidth,
              icon: Icons.badge_outlined,
              title: 'Directorio médico',
              description: 'Consultar profesionales y especialidades',
              onTap: onOpenDoctors,
            ),
            _ActionCard(
              width: cardWidth,
              icon: Icons.calendar_month_outlined,
              title: 'Agendas y disponibilidad',
              description: 'Revisar horarios por profesional',
              onTap: onOpenSchedules,
            ),
            _ActionCard(
              width: cardWidth,
              icon: Icons.event_note_outlined,
              title: 'Monitor de turnos',
              description: 'Ver turnos registrados',
              onTap: onOpenAppointments,
            ),
          ],
        );
      },
    );
  }
}

class _PatientSelectionDialog extends StatefulWidget {
  const _PatientSelectionDialog({required this.patients});

  final List<Patient> patients;

  @override
  State<_PatientSelectionDialog> createState() =>
      _PatientSelectionDialogState();
}

class _PatientSelectionDialogState extends State<_PatientSelectionDialog> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final filteredPatients = widget.patients
        .where((patient) {
          return patient.name.toLowerCase().contains(query) ||
              patient.dni.toLowerCase().contains(query);
        })
        .toList(growable: false);

    return AlertDialog(
      title: const Text('Seleccionar paciente'),
      content: SizedBox(
        width: 520,
        height: MediaQuery.sizeOf(context).height * 0.65,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Buscar paciente',
                hintText: 'Nombre o DNI',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${filteredPatients.length} de ${widget.patients.length} pacientes',
                style: const TextStyle(color: AppColors.slate500, fontSize: 12),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: filteredPatients.isEmpty
                  ? const Center(child: Text('No hay pacientes que coincidan.'))
                  : ListView.builder(
                      itemCount: filteredPatients.length,
                      itemBuilder: (context, index) {
                        final patient = filteredPatients[index];
                        return ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline_rounded),
                          ),
                          title: Text(patient.name),
                          subtitle: Text('DNI ${patient.dni}'),
                          onTap: () => Navigator.pop(context, patient),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

class _AppointmentsAgendaDialog extends StatefulWidget {
  const _AppointmentsAgendaDialog({
    required this.appointments,
    required this.canBook,
    required this.onBook,
  });

  final List<Appointment> appointments;
  final bool canBook;
  final VoidCallback onBook;

  @override
  State<_AppointmentsAgendaDialog> createState() =>
      _AppointmentsAgendaDialogState();
}

class _AppointmentsAgendaDialogState extends State<_AppointmentsAgendaDialog> {
  final _searchController = TextEditingController();
  AppointmentStatus? _statusFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _dateGroup(Appointment appointment) {
    final separator = appointment.dateTime.indexOf(' - ');
    return separator < 0
        ? appointment.dateTime.trim()
        : appointment.dateTime.substring(0, separator).trim();
  }

  List<_AgendaItem> _buildItems() {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.appointments.where((appointment) {
      final matchesStatus =
          _statusFilter == null || appointment.status == _statusFilter;
      final searchable = [
        appointment.doctor.name,
        appointment.patientId,
        appointment.reason,
        appointment.dateTime,
        appointment.office,
        appointment.branch,
      ].join(' ').toLowerCase();
      return matchesStatus && (query.isEmpty || searchable.contains(query));
    }).toList()..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    final groups = <String, List<Appointment>>{};
    for (final appointment in filtered) {
      groups.putIfAbsent(_dateGroup(appointment), () => []).add(appointment);
    }
    final items = <_AgendaItem>[];
    for (final entry in groups.entries) {
      items.add(_AgendaItem.header(entry.key, entry.value.length));
      items.addAll(entry.value.map(_AgendaItem.appointment));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildItems();
    return AlertDialog(
      title: const Text('Agenda de turnos'),
      content: SizedBox(
        width: 760,
        height: MediaQuery.sizeOf(context).height * 0.68,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Buscar turno',
                hintText: 'Paciente, profesional, fecha o motivo',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AppointmentStatus?>(
              initialValue: _statusFilter,
              decoration: const InputDecoration(
                labelText: 'Estado',
                isDense: true,
              ),
              items: const [
                DropdownMenuItem<AppointmentStatus?>(
                  value: null,
                  child: Text('Todos los estados'),
                ),
                DropdownMenuItem(
                  value: AppointmentStatus.booked,
                  child: Text('Confirmados'),
                ),
                DropdownMenuItem(
                  value: AppointmentStatus.attended,
                  child: Text('Atendidos'),
                ),
                DropdownMenuItem(
                  value: AppointmentStatus.cancelled,
                  child: Text('Cancelados'),
                ),
              ],
              onChanged: (status) => setState(() => _statusFilter = status),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${items.where((item) => item.appointment != null).length} turnos',
                style: const TextStyle(color: AppColors.slate500),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: items.isEmpty
                  ? const Center(
                      child: Text(
                        'No hay turnos que coincidan con la búsqueda.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        if (item.appointment case final appointment?) {
                          return _AppointmentRow(appointment: appointment);
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 12, bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.groupLabel!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.slate700,
                                  ),
                                ),
                              ),
                              Text(
                                '${item.groupCount} turnos',
                                style: const TextStyle(
                                  color: AppColors.slate500,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
        FilledButton.icon(
          onPressed: widget.canBook
              ? () {
                  Navigator.pop(context);
                  widget.onBook();
                }
              : null,
          icon: const Icon(Icons.add),
          label: const Text('Agendar turno'),
        ),
      ],
    );
  }
}

class _AgendaItem {
  const _AgendaItem._({this.groupLabel, this.groupCount, this.appointment});

  factory _AgendaItem.header(String label, int count) =>
      _AgendaItem._(groupLabel: label, groupCount: count);

  factory _AgendaItem.appointment(Appointment appointment) =>
      _AgendaItem._(appointment: appointment);

  final String? groupLabel;
  final int? groupCount;
  final Appointment? appointment;
}

class _AdminHeader extends StatelessWidget {
  const _AdminHeader({
    required this.userName,
    required this.onLogout,
    required this.onRefresh,
  });

  final String userName;
  final Future<void> Function() onLogout;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.skybrand100,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.local_hospital_rounded,
            color: AppColors.skybrand700,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Clínica Vitalis',
                style: TextStyle(
                  color: AppColors.slate800,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Portal administrativo',
                style: TextStyle(color: AppColors.slate500, fontSize: 13),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Actualizar resumen',
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
        PopupMenuButton<String>(
          tooltip: 'Cuenta de $userName',
          onSelected: (value) {
            if (value == 'logout') onLogout();
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'logout', child: Text('Cerrar sesión')),
          ],
          child: CircleAvatar(
            backgroundColor: AppColors.skybrand600,
            child: Text(
              userName.isEmpty ? 'A' : userName[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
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
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.slate200),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.slate800,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.slate500,
                    fontSize: 13,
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

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: AppColors.slate200),
          borderRadius: BorderRadius.circular(18),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          mouseCursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.skybrand50,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: AppColors.skybrand700),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.slate800,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.slate400),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentAppointments extends StatelessWidget {
  const _RecentAppointments({
    required this.appointments,
    required this.onSeeAll,
  });

  final List<Appointment> appointments;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final visible = appointments.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Actividad de turnos',
                style: TextStyle(
                  color: AppColors.slate800,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(onPressed: onSeeAll, child: const Text('Ver todos')),
          ],
        ),
        const SizedBox(height: 8),
        if (visible.isEmpty)
          const _EmptyAppointments()
        else
          Card(
            margin: EdgeInsets.zero,
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              side: const BorderSide(color: AppColors.slate200),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                for (var index = 0; index < visible.length; index++) ...[
                  _AppointmentRow(appointment: visible[index]),
                  if (index != visible.length - 1)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _AppointmentRow extends StatelessWidget {
  const _AppointmentRow({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (appointment.status) {
      AppointmentStatus.booked => 'Confirmado',
      AppointmentStatus.attended => 'Atendido',
      AppointmentStatus.cancelled => 'Cancelado',
    };
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: AppColors.skybrand50,
        child: Icon(
          Icons.event_outlined,
          color: AppColors.skybrand700,
          size: 20,
        ),
      ),
      title: Text(
        appointment.doctor.name,
        style: const TextStyle(
          color: AppColors.slate800,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        '${appointment.dateTime} · ${appointment.office}',
        style: const TextStyle(color: AppColors.slate500, fontSize: 12),
      ),
      trailing: Text(
        statusLabel,
        style: TextStyle(
          color: appointment.status == AppointmentStatus.booked
              ? AppColors.emerald600
              : AppColors.slate500,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _EmptyAppointments extends StatelessWidget {
  const _EmptyAppointments();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.slate200),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Text(
        'Todavía no hay turnos para mostrar.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.slate500),
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.rose50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.rose600),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
