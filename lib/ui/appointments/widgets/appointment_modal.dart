import 'package:flutter/material.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../domain/models/doctor.dart';
import '../../../domain/models/time_slot.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/view_models/connectivity_view_model.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../../core/widgets/modal_sheet_header.dart';
import '../../core/widgets/offline_banner.dart';
import '../view_models/appointment_view_model.dart';
import 'appointment_confirmation_modal.dart';

class AppointmentModal extends StatefulWidget {
  const AppointmentModal({
    super.key,
    required this.viewModel,
    this.patientId,
    this.patientName,
    this.connectivityViewModel,
    this.appCapabilities,
  });

  final AppointmentViewModel viewModel;
  final String? patientId;
  final String? patientName;
  final ConnectivityViewModel? connectivityViewModel;
  final AppCapabilities? appCapabilities;

  @override
  State<AppointmentModal> createState() => _AppointmentModalState();
}

class _AppointmentModalState extends State<AppointmentModal> {
  late final ConnectivityViewModel _connectivityViewModel;
  bool _ownsConnectivityViewModel = false;
  late final AppLifecycleListener _lifecycleListener;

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
    widget.viewModel.loadDraft();
    _lifecycleListener = AppLifecycleListener(
      onHide: () {
        widget.viewModel.saveDraft();
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    if (_ownsConnectivityViewModel) {
      _connectivityViewModel.dispose();
    }
    super.dispose();
  }

  static const List<String> _defaultSpecialties = [
    'Cardiología',
    'Dermatología',
    'Pediatría',
    'Traumatología',
    'Medicina General',
  ];

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return ListenableBuilder(
      listenable: Listenable.merge([viewModel, _connectivityViewModel]),
      builder: (context, _) {
        final availableSpecialties = viewModel.specialties.isNotEmpty
            ? viewModel.specialties
            : _defaultSpecialties;
        final filtered = viewModel.filteredDoctors;

        Future<void> selectCalendarDate() async {
          final today = DateUtils.dateOnly(DateTime.now());
          final initialDate = viewModel.selectedDate.isBefore(today)
              ? today
              : viewModel.selectedDate;
          final selectedDate = await showDatePicker(
            context: context,
            initialDate: initialDate,
            firstDate: today,
            lastDate: today.add(const Duration(days: 90)),
            helpText: 'Selecciona una fecha disponible',
          );
          if (!mounted) return;
          if (selectedDate != null) viewModel.selectDate(selectedDate);
        }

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
              children: [
                OfflineBanner(
                  viewModel: _connectivityViewModel,
                  hasCachedData: viewModel.hasCachedData,
                ),
                const SizedBox(height: 8),
                ModalSheetHeader(
                  title: 'Solicitar Nuevo Turno',
                  icon: Icons.calendar_month_rounded,
                  actions: [
                    IconButton(
                      tooltip: 'Elegir fecha',
                      onPressed: selectCalendarDate,
                      icon: const Icon(
                        Icons.date_range_rounded,
                        color: AppColors.skybrand600,
                      ),
                    ),
                  ],
                  onClose: () => Navigator.pop(context),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      const Text(
                        '1. SELECCIONA ESPECIALIDAD',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.slate700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _SpecialtyChipsSelector(
                        specialties: availableSpecialties,
                        selectedSpecialty: viewModel.selectedSpecialty,
                        onSelected: viewModel.selectSpecialty,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.slate50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.slate200),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            value:
                                availableSpecialties.contains(
                                  viewModel.selectedSpecialty,
                                )
                                ? viewModel.selectedSpecialty
                                : null,
                            hint: const Text(
                              '-- Seleccionar --',
                              style: TextStyle(fontSize: 12),
                            ),
                            items: availableSpecialties
                                .map(
                                  (spec) => DropdownMenuItem(
                                    value: spec,
                                    child: Text(
                                      spec,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: viewModel.selectSpecialty,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '2. SELECCIONA PROFESIONAL',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.slate700,
                            ),
                          ),
                          if (filtered.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.skybrand50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.skybrand200,
                                ),
                              ),
                              child: Text(
                                '${filtered.length} disponible${filtered.length == 1 ? '' : 's'}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.skybrand700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (filtered.isEmpty)
                        _DoctorEmptyFeedback(
                          selectedSpecialty: viewModel.selectedSpecialty,
                          onClearFilter: () => viewModel.selectSpecialty(null),
                        )
                      else
                        Column(
                          children: filtered
                              .map(
                                (doc) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: _DoctorOptionCard(
                                    doctor: doc,
                                    isSelected:
                                        viewModel.selectedDoctor?.id == doc.id,
                                    onSelect: () => viewModel.selectDoctor(doc),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '3. FECHA Y HORA DISPONIBLES',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.slate700,
                            ),
                          ),
                          Text(
                            viewModel.formattedSelectedDate,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.skybrand700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _HorizontalDateCalendarSelector(
                        baseDate: viewModel.initialBaseDate,
                        selectedDate: viewModel.selectedDate,
                        onDateSelected: viewModel.selectDate,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        readOnly: true,
                        onTap: selectCalendarDate,
                        decoration: InputDecoration(
                          hintText: viewModel.formattedSelectedDate,
                          hintStyle: const TextStyle(
                            fontSize: 12,
                            color: AppColors.slate800,
                          ),
                          prefixIcon: const Icon(
                            Icons.date_range_rounded,
                            size: 18,
                            color: AppColors.skybrand600,
                          ),
                          fillColor: AppColors.slate50,
                          filled: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.slate200,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.slate200,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (viewModel.isLoadingSlots)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        )
                      else if (viewModel.availableSlots.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'No hay horarios disponibles para la fecha seleccionada.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.slate500,
                            ),
                          ),
                        )
                      else ...[
                        _GroupedTimeSlotsSection(
                          title: 'Turnos Mañana (08:00 - 13:00)',
                          icon: Icons.wb_sunny_outlined,
                          iconColor: AppColors.amber600,
                          slots: viewModel.morningSlots,
                          selectedTime: viewModel.selectedTime,
                          onTimeSelected: viewModel.selectTime,
                        ),
                        const SizedBox(height: 12),
                        _GroupedTimeSlotsSection(
                          title: 'Turnos Tarde (13:00 - 19:00)',
                          icon: Icons.nights_stay_outlined,
                          iconColor: AppColors.skybrand700,
                          slots: viewModel.afternoonSlots,
                          selectedTime: viewModel.selectedTime,
                          onTimeSelected: viewModel.selectTime,
                        ),
                        const SizedBox(height: 14),
                        if (viewModel.selectedDoctor != null) ...[
                          _AppointmentSummaryPreview(
                            doctor: viewModel.selectedDoctor!,
                            specialty:
                                viewModel.selectedSpecialty ??
                                viewModel.selectedDoctor!.specialty,
                            date: viewModel.formattedSelectedDate,
                            time: viewModel.selectedTime,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed:
                        (viewModel.selectedDoctor == null ||
                            !_connectivityViewModel.canPerformMutations ||
                            viewModel.bookingStatus == LoadingStatus.loading)
                        ? null
                        : () async {
                            final confirmed =
                                await AppointmentConfirmationModal.show(
                                  context,
                                  viewModel: viewModel,
                                  patientId: widget.patientId,
                                  patientName: widget.patientName,
                                  canPerformMutations: _connectivityViewModel
                                      .canPerformMutations,
                                );
                            if (confirmed == true && context.mounted) {
                              Navigator.pop(context);
                              if (viewModel.lastReminderPermissionGranted) {
                                ToastHelper.showSuccess(
                                  context,
                                  '¡Turno solicitado con éxito! Te enviamos la confirmación.',
                                );
                              } else {
                                ToastHelper.showWarning(
                                  context,
                                  'Turno confirmado. Sin permiso de notificaciones, verás el recordatorio dentro de la app.',
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.skybrand600,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.slate200,
                      disabledForegroundColor: AppColors.slate400,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: viewModel.bookingStatus == LoadingStatus.loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Text(
                            'Confirmar y Agendar Turno',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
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

class _HorizontalDateCalendarSelector extends StatelessWidget {
  const _HorizontalDateCalendarSelector({
    required this.baseDate,
    required this.selectedDate,
    required this.onDateSelected,
  });

  final DateTime baseDate;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateSelected;

  static const List<String> _weekdays = [
    'LUN',
    'MAR',
    'MIÉ',
    'JUE',
    'VIE',
    'SÁB',
    'DOM',
  ];
  static const List<String> _months = [
    'ENE',
    'FEB',
    'MAR',
    'ABR',
    'MAY',
    'JUN',
    'JUL',
    'AGO',
    'SEP',
    'OCT',
    'NOV',
    'DIC',
  ];

  @override
  Widget build(BuildContext context) {
    final days = List.generate(7, (i) => baseDate.add(Duration(days: i)));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: days.map((date) {
          final isSelected =
              selectedDate.year == date.year &&
              selectedDate.month == date.month &&
              selectedDate.day == date.day;
          final weekdayLabel = _weekdays[date.weekday - 1];
          final monthLabel = _months[date.month - 1];

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: InkWell(
              onTap: () => onDateSelected(date),
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 60,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 4,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.skybrand600 : AppColors.slate50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.skybrand600
                        : AppColors.slate200,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.skybrand600.withValues(alpha: 0.2),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  children: [
                    Text(
                      weekdayLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white70 : AppColors.slate500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      date.day.toString().padLeft(2, '0'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : AppColors.slate800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      monthLabel,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white70 : AppColors.slate400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _GroupedTimeSlotsSection extends StatelessWidget {
  const _GroupedTimeSlotsSection({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.slots,
    required this.selectedTime,
    required this.onTimeSelected,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final List<TimeSlot> slots;
  final String selectedTime;
  final ValueChanged<String> onTimeSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: iconColor),
            const SizedBox(width: 6),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.slate600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (slots.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'No hay turnos disponibles para esta franja',
              style: TextStyle(fontSize: 10, color: AppColors.slate400),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: slots.map((slot) {
              return _TimeSlotButton(
                time: slot.label,
                isAvailable: slot.isAvailable,
                isSelected: selectedTime == slot.label,
                onPressed: () {
                  if (slot.isAvailable) {
                    onTimeSelected(slot.label);
                  }
                },
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _SpecialtyChipsSelector extends StatelessWidget {
  const _SpecialtyChipsSelector({
    required this.specialties,
    required this.selectedSpecialty,
    required this.onSelected,
  });

  final List<String> specialties;
  final String? selectedSpecialty;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final isAllSelected =
        selectedSpecialty == null || selectedSpecialty == 'Todas';

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6.0),
            child: ChoiceChip(
              label: const Text('Todas', style: TextStyle(fontSize: 11)),
              selected: isAllSelected,
              selectedColor: AppColors.skybrand600,
              backgroundColor: AppColors.slate50,
              labelStyle: TextStyle(
                color: isAllSelected ? Colors.white : AppColors.slate700,
                fontWeight: isAllSelected ? FontWeight.bold : FontWeight.normal,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isAllSelected
                      ? AppColors.skybrand600
                      : AppColors.slate200,
                ),
              ),
              onSelected: (_) => onSelected(null),
            ),
          ),
          ...specialties.map((specialty) {
            final isSelected = selectedSpecialty == specialty;
            return Padding(
              padding: const EdgeInsets.only(right: 6.0),
              child: ChoiceChip(
                label: Text(specialty, style: const TextStyle(fontSize: 11)),
                selected: isSelected,
                selectedColor: AppColors.skybrand600,
                backgroundColor: AppColors.slate50,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.slate700,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.skybrand600
                        : AppColors.slate200,
                  ),
                ),
                onSelected: (selected) =>
                    onSelected(selected ? specialty : null),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _DoctorOptionCard extends StatelessWidget {
  const _DoctorOptionCard({
    required this.doctor,
    required this.isSelected,
    required this.onSelect,
  });

  final Doctor doctor;
  final bool isSelected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onSelect,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.skybrand50 : AppColors.slate50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? AppColors.skybrand500 : AppColors.slate200,
              width: isSelected ? 1.8 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.skybrand500.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.skybrand600
                        : AppColors.slate400,
                    width: 2,
                  ),
                  color: isSelected
                      ? AppColors.skybrand600
                      : Colors.transparent,
                ),
                child: isSelected
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Image.network(
                  doctor.photoUrl,
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 44,
                    height: 44,
                    color: AppColors.slate200,
                    child: const Icon(
                      Icons.person,
                      color: AppColors.slate400,
                      size: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            doctor.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.slate800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (doctor.medicalLicense.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.skybrand100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              doctor.medicalLicense,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: AppColors.skybrand700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${doctor.specialty} • ${doctor.branch}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                      ),
                    ),
                    if (doctor.allSpecialties.length > 1) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: doctor.allSpecialties.map((spec) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.slate200),
                            ),
                            child: Text(
                              spec,
                              style: const TextStyle(
                                fontSize: 9,
                                color: AppColors.slate600,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DoctorEmptyFeedback extends StatelessWidget {
  const _DoctorEmptyFeedback({
    required this.selectedSpecialty,
    required this.onClearFilter,
  });

  final String? selectedSpecialty;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_search_rounded,
              size: 32,
              color: AppColors.slate400,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'No hay profesionales disponibles',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.slate700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            selectedSpecialty != null
                ? 'No encontramos médicos activos para "$selectedSpecialty".'
                : 'No se encontraron médicos disponibles en este momento.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.slate500),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onClearFilter,
            icon: const Icon(Icons.refresh, size: 14),
            label: const Text(
              'Ver todos los profesionales',
              style: TextStyle(fontSize: 11),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.skybrand600,
              side: const BorderSide(color: AppColors.skybrand400),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeSlotButton extends StatelessWidget {
  const _TimeSlotButton({
    required this.time,
    required this.isSelected,
    required this.onPressed,
    this.isAvailable = true,
  });

  final String time;
  final bool isSelected;
  final VoidCallback onPressed;
  final bool isAvailable;

  @override
  Widget build(BuildContext context) {
    if (!isAvailable) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.slate100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.slate200),
        ),
        child: Text(
          '$time (Ocupado)',
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.slate400,
            decoration: TextDecoration.lineThrough,
          ),
        ),
      );
    }

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: isSelected ? AppColors.skybrand50 : Colors.white,
        side: BorderSide(
          color: isSelected ? AppColors.skybrand500 : AppColors.slate200,
          width: isSelected ? 1.5 : 1.0,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(
        time,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: isSelected ? AppColors.skybrand700 : AppColors.slate600,
        ),
      ),
    );
  }
}

class _AppointmentSummaryPreview extends StatelessWidget {
  const _AppointmentSummaryPreview({
    required this.doctor,
    required this.specialty,
    required this.date,
    required this.time,
  });

  final Doctor doctor;
  final String specialty;
  final String date;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.skybrand50.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.skybrand200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.skybrand600,
              ),
              SizedBox(width: 8),
              Text(
                'RESUMEN PREVIO DEL TURNO',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.skybrand700,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  doctor.photoUrl,
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 34,
                    height: 34,
                    color: AppColors.slate200,
                    child: const Icon(
                      Icons.person,
                      size: 18,
                      color: AppColors.slate500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctor.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate800,
                      ),
                    ),
                    Text(
                      '$specialty • ${doctor.medicalLicense.isNotEmpty ? doctor.medicalLicense : doctor.branch}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$date  •  $time',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate700,
                  ),
                ),
                const Text(
                  'Consultorio 204',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.skybrand600,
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
