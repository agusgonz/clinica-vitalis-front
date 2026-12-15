import 'package:flutter/material.dart';

import '../../../domain/models/doctor.dart';
import '../../../domain/models/doctor_schedule.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/widgets/modal_error_state.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../../core/widgets/modal_sheet_header.dart';
import '../view_models/doctor_schedule_view_model.dart';

class DoctorScheduleModal extends StatefulWidget {
  const DoctorScheduleModal({super.key, required this.viewModel});

  final DoctorScheduleViewModel viewModel;

  @override
  State<DoctorScheduleModal> createState() => _DoctorScheduleModalState();
}

class _DoctorScheduleModalState extends State<DoctorScheduleModal> {
  @override
  void initState() {
    super.initState();
    if (widget.viewModel.status == LoadingStatus.initial) {
      widget.viewModel.load();
    }
  }

  Future<void> _editSchedule([DoctorSchedule? schedule]) async {
    final editedSchedule = await showDialog<DoctorSchedule>(
      context: context,
      builder: (_) => _ScheduleEditorDialog(
        doctors: widget.viewModel.doctors,
        schedule: schedule,
      ),
    );
    if (editedSchedule == null || !mounted) return;

    final saved = await widget.viewModel.saveSchedule(editedSchedule);
    if (!mounted) return;
    if (saved) {
      ToastHelper.showSuccess(context, 'Disponibilidad guardada.');
    } else {
      ToastHelper.showError(context, 'No se pudo guardar la disponibilidad.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final schedules = widget.viewModel.filteredSchedules;

        return ModalEscapeWrapper(
          child: Container(
            height: MediaQuery.sizeOf(context).height * 0.90,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ModalSheetHeader(
                  title: 'Agendas y Disponibilidad Médica',
                  subtitle: 'Supervisión de Franjas y Consultorios',
                  icon: Icons.calendar_view_week_rounded,
                  onClose: () => Navigator.pop(context),
                ),
                const SizedBox(height: 8),
                _ScheduleViewModeSelector(
                  currentMode: widget.viewModel.viewMode,
                  onModeChanged: widget.viewModel.toggleViewMode,
                ),
                const SizedBox(height: 10),
                _DoctorFilterDropdown(
                  doctors: widget.viewModel.doctors,
                  selectedDoctor: widget.viewModel.selectedDoctor,
                  onDoctorSelected: widget.viewModel.selectDoctor,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed:
                        (widget.viewModel.doctors.isEmpty ||
                            widget.viewModel.isSaving ||
                            widget.viewModel.status == LoadingStatus.loading)
                        ? null
                        : () => _editSchedule(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar disponibilidad'),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: widget.viewModel.status == LoadingStatus.loading
                      ? const Center(child: CircularProgressIndicator())
                      : widget.viewModel.status == LoadingStatus.error &&
                            schedules.isEmpty
                      ? ModalErrorState(
                          message:
                              widget.viewModel.errorMessage ??
                              'No se pudieron cargar las agendas médicas.',
                          onRetry: widget.viewModel.load,
                        )
                      : schedules.isEmpty
                      ? const _ScheduleEmptyState()
                      : widget.viewModel.viewMode == ScheduleViewMode.grid
                      ? _ScheduleGridView(
                          schedules: schedules,
                          findDoctor: widget.viewModel.findDoctorById,
                          onEdit: _editSchedule,
                        )
                      : _ScheduleWeeklyCalendarView(
                          viewModel: widget.viewModel,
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

class _ScheduleViewModeSelector extends StatelessWidget {
  const _ScheduleViewModeSelector({
    required this.currentMode,
    required this.onModeChanged,
  });

  final ScheduleViewMode currentMode;
  final ValueChanged<ScheduleViewMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<ScheduleViewMode>(
        segments: const [
          ButtonSegment<ScheduleViewMode>(
            value: ScheduleViewMode.grid,
            label: Text('Grilla Horaria'),
            icon: Icon(Icons.grid_view_rounded, size: 16),
          ),
          ButtonSegment<ScheduleViewMode>(
            value: ScheduleViewMode.weeklyCalendar,
            label: Text('Calendario Semanal'),
            icon: Icon(Icons.calendar_month_rounded, size: 16),
          ),
        ],
        selected: {currentMode},
        onSelectionChanged: (selection) {
          if (selection.isNotEmpty) {
            onModeChanged(selection.first);
          }
        },
      ),
    );
  }
}

class _DoctorFilterDropdown extends StatelessWidget {
  const _DoctorFilterDropdown({
    required this.doctors,
    required this.selectedDoctor,
    required this.onDoctorSelected,
  });

  final List<Doctor> doctors;
  final Doctor? selectedDoctor;
  final ValueChanged<Doctor?> onDoctorSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<Doctor?>(
          isExpanded: true,
          value: selectedDoctor,
          hint: const Text(
            'Todos los profesionales',
            style: TextStyle(fontSize: 12),
          ),
          items: [
            const DropdownMenuItem<Doctor?>(
              value: null,
              child: Text(
                'Todos los profesionales',
                style: TextStyle(fontSize: 12),
              ),
            ),
            ...doctors.map(
              (doc) => DropdownMenuItem<Doctor?>(
                value: doc,
                child: Text(
                  '${doc.name} (${doc.specialty})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
          onChanged: onDoctorSelected,
        ),
      ),
    );
  }
}

class _ScheduleGridView extends StatelessWidget {
  const _ScheduleGridView({
    required this.schedules,
    required this.findDoctor,
    required this.onEdit,
  });

  final List<DoctorSchedule> schedules;
  final Doctor? Function(String) findDoctor;
  final ValueChanged<DoctorSchedule> onEdit;

  static const List<String> _dayNames = [
    'Domingo',
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
  ];

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: schedules.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final schedule = schedules[index];
        final doctor = findDoctor(schedule.doctorId);
        final dayName = _dayNames[schedule.dayOfWeek.clamp(0, 6)];

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.skybrand50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.skybrand200),
                ),
                child: const Icon(
                  Icons.schedule_rounded,
                  color: AppColors.skybrand600,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          doctor?.name ?? 'Médico Asignado',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.slate800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.emerald50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            dayName,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.emerald600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${doctor?.specialty ?? ''} • ${schedule.office}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time_rounded,
                          size: 13,
                          color: AppColors.slate400,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${schedule.startTime} - ${schedule.endTime} hs (${schedule.slotDurationMinutes} min / turno)',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.slate700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Editar disponibilidad',
                onPressed: () => onEdit(schedule),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ScheduleEditorDialog extends StatefulWidget {
  const _ScheduleEditorDialog({required this.doctors, this.schedule});

  final List<Doctor> doctors;
  final DoctorSchedule? schedule;

  @override
  State<_ScheduleEditorDialog> createState() => _ScheduleEditorDialogState();
}

class _ScheduleEditorDialogState extends State<_ScheduleEditorDialog> {
  static const List<MapEntry<int, String>> _weekDays = [
    MapEntry(0, 'Domingo'),
    MapEntry(1, 'Lunes'),
    MapEntry(2, 'Martes'),
    MapEntry(3, 'Miércoles'),
    MapEntry(4, 'Jueves'),
    MapEntry(5, 'Viernes'),
    MapEntry(6, 'Sábado'),
  ];
  static const List<int> _slotDurations = [15, 20, 30, 45, 60];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final TextEditingController _officeController;
  String? _doctorId;
  int _dayOfWeek = 1;
  int _slotDuration = 30;

  @override
  void initState() {
    super.initState();
    final schedule = widget.schedule;
    _doctorId =
        schedule?.doctorId ??
        (widget.doctors.isEmpty ? null : widget.doctors.first.id);
    _dayOfWeek = schedule?.dayOfWeek ?? 1;
    _slotDuration = schedule?.slotDurationMinutes ?? 30;
    _startController = TextEditingController(
      text: schedule?.startTime ?? '08:00',
    );
    _endController = TextEditingController(text: schedule?.endTime ?? '13:00');
    _officeController = TextEditingController(
      text: schedule?.office ?? 'Consultorio 1',
    );
  }

  @override
  void dispose() {
    _startController.dispose();
    _endController.dispose();
    _officeController.dispose();
    super.dispose();
  }

  int? _minutes(String? value) {
    if (value == null ||
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value)) {
      return null;
    }
    final parts = value.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false) || _doctorId == null) {
      return;
    }
    final previous = widget.schedule;
    Navigator.pop(
      context,
      DoctorSchedule(
        id: previous?.id ?? '',
        doctorId: _doctorId!,
        dayOfWeek: _dayOfWeek,
        startTime: _startController.text.trim(),
        endTime: _endController.text.trim(),
        slotDurationMinutes: _slotDuration,
        office: _officeController.text.trim(),
        isActive: previous?.isActive ?? true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.schedule == null
            ? 'Agregar disponibilidad médica'
            : 'Editar disponibilidad',
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: FocusTraversalGroup(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _doctorId,
                    decoration: const InputDecoration(labelText: 'Profesional'),
                    items: widget.doctors
                        .map(
                          (doctor) => DropdownMenuItem(
                            value: doctor.id,
                            child: Text(doctor.name),
                          ),
                        )
                        .toList(),
                    validator: (value) =>
                        value == null ? 'Selecciona un profesional' : null,
                    onChanged: (value) => setState(() => _doctorId = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _dayOfWeek,
                    decoration: const InputDecoration(
                      labelText: 'Día de atención',
                    ),
                    items: _weekDays
                        .map(
                          (day) => DropdownMenuItem(
                            value: day.key,
                            child: Text(day.value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _dayOfWeek = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _startController,
                    decoration: const InputDecoration(
                      labelText: 'Hora de inicio (HH:mm)',
                    ),
                    validator: (value) =>
                        _minutes(value) == null ? 'Usa el formato HH:mm' : null,
                  ),
                  TextFormField(
                    controller: _endController,
                    decoration: const InputDecoration(
                      labelText: 'Hora de fin (HH:mm)',
                    ),
                    validator: (value) {
                      final end = _minutes(value);
                      final start = _minutes(_startController.text);
                      if (end == null) return 'Usa el formato HH:mm';
                      if (start == null || end <= start) {
                        return 'La hora de fin debe ser posterior al inicio';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _officeController,
                    decoration: const InputDecoration(labelText: 'Consultorio'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Ingresa el consultorio'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _slotDuration,
                    decoration: const InputDecoration(
                      labelText: 'Duración del turno',
                    ),
                    items: _slotDurations
                        .map(
                          (minutes) => DropdownMenuItem(
                            value: minutes,
                            child: Text('$minutes minutos'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _slotDuration = value);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar horario')),
      ],
    );
  }
}

class _ScheduleWeeklyCalendarView extends StatelessWidget {
  const _ScheduleWeeklyCalendarView({required this.viewModel});

  final DoctorScheduleViewModel viewModel;

  static const List<Map<String, dynamic>> _weekDays = [
    {'name': 'Lunes', 'dayOfWeek': 1},
    {'name': 'Martes', 'dayOfWeek': 2},
    {'name': 'Miércoles', 'dayOfWeek': 3},
    {'name': 'Jueves', 'dayOfWeek': 4},
    {'name': 'Viernes', 'dayOfWeek': 5},
    {'name': 'Sábado', 'dayOfWeek': 6},
  ];

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: _weekDays.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final dayInfo = _weekDays[index];
        final dayName = dayInfo['name'] as String;
        final dayOfWeek = dayInfo['dayOfWeek'] as int;
        final daySchedules = viewModel.schedulesForDay(dayOfWeek);

        return Container(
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
                    dayName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.slate800,
                    ),
                  ),
                  Text(
                    '${daySchedules.length} agenda${daySchedules.length == 1 ? '' : 's'}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (daySchedules.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Text(
                      'Sin atención programada',
                      style: TextStyle(fontSize: 11, color: AppColors.slate400),
                    ),
                  ),
                )
              else
                ...daySchedules.map((schedule) {
                  final doctor = viewModel.findDoctorById(schedule.doctorId);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6.0),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.slate50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.person,
                            size: 16,
                            color: AppColors.skybrand600,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              doctor?.name ?? 'Médico',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.slate800,
                              ),
                            ),
                          ),
                          Text(
                            '${schedule.startTime} - ${schedule.endTime} hs',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.skybrand700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

class _ScheduleEmptyState extends StatelessWidget {
  const _ScheduleEmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.event_busy_rounded, size: 48, color: AppColors.slate400),
          SizedBox(height: 12),
          Text(
            'No hay agendas disponibles',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.slate700,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'No se encontraron configuraciones de horario para este criterio.',
            style: TextStyle(fontSize: 11, color: AppColors.slate500),
          ),
        ],
      ),
    );
  }
}
