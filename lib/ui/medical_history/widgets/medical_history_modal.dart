import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../domain/models/clinical_encounter.dart';
import '../../../domain/models/medical_problem.dart';
import '../../../domain/models/patient_medical_history.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/view_models/connectivity_view_model.dart';
import '../../core/widgets/modal_error_state.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../../core/widgets/modal_sheet_header.dart';
import '../../core/widgets/offline_banner.dart';
import '../view_models/medical_history_view_model.dart';

class MedicalHistoryModal extends StatefulWidget {
  const MedicalHistoryModal({
    super.key,
    required this.viewModel,
    this.connectivityViewModel,
    this.appCapabilities,
    this.initialTabIndex = 0,
  });

  final MedicalHistoryViewModel viewModel;
  final ConnectivityViewModel? connectivityViewModel;
  final AppCapabilities? appCapabilities;
  final int initialTabIndex;

  @override
  State<MedicalHistoryModal> createState() => _MedicalHistoryModalState();
}

class _MedicalHistoryModalState extends State<MedicalHistoryModal>
    with WidgetsBindingObserver {
  late final ConnectivityViewModel _connectivityViewModel;
  bool _ownsConnectivityViewModel = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
  void didHaveMemoryPressure() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsConnectivityViewModel) {
      _connectivityViewModel.dispose();
    }
    super.dispose();
  }

  void _openEncounterDetail(BuildContext context, ClinicalEncounter encounter) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EncounterDetailSheet(encounter: encounter),
    );
  }

  Future<void> _copyPrescription(
    BuildContext context,
    ClinicalPrescription prescription,
  ) async {
    await Clipboard.setData(ClipboardData(text: prescription.planInstructions));
    if (context.mounted) {
      showAppToast(context, 'Indicaciones copiadas al portapapeles');
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeInitialIndex = widget.initialTabIndex.clamp(0, 2);
    return DefaultTabController(
      length: 3,
      initialIndex: safeInitialIndex,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.viewModel,
          _connectivityViewModel,
        ]),
        builder: (context, _) {
          final hasCachedData = widget.viewModel.hasCachedData;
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OfflineBanner(
                    viewModel: _connectivityViewModel,
                    hasCachedData: hasCachedData,
                    lastSyncMessage: widget.viewModel.lastSyncFormatted,
                  ),
                  const SizedBox(height: 8),
                  ModalSheetHeader(
                    title: 'Mi Historia Clínica',
                    icon: Icons.description_outlined,
                    onClose: () => Navigator.pop(context),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Registro de solo lectura de tus consultas, diagnósticos e indicaciones médicas.',
                    style: TextStyle(fontSize: 11, color: AppColors.slate500),
                  ),
                  const SizedBox(height: 10),
                  const TabBar(
                    isScrollable: true,
                    tabs: [
                      Tab(text: 'Consultas'),
                      Tab(text: 'Diagnósticos'),
                      Tab(text: 'Indicaciones'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child:
                        widget.viewModel.status == LoadingStatus.loading &&
                            !hasCachedData
                        ? const Center(child: CircularProgressIndicator())
                        : widget.viewModel.status == LoadingStatus.error &&
                              !hasCachedData
                        ? ModalErrorState(
                            message:
                                widget.viewModel.errorMessage ??
                                'No se pudo cargar tu historia clínica.',
                            onRetry: widget.viewModel.load,
                          )
                        : TabBarView(
                            children: [
                              _EncountersTab(
                                encounters: widget.viewModel.encounters,
                                onRefresh: () => widget.viewModel.load(
                                  forceRefresh: true,
                                  silent: hasCachedData,
                                ),
                                onSelectEncounter: (encounter) =>
                                    _openEncounterDetail(context, encounter),
                              ),
                              _DiagnosesTab(
                                problems:
                                    widget.viewModel.filteredMedicalProblems,
                                totalCount:
                                    widget.viewModel.medicalProblems.length,
                                selectedCategory:
                                    widget.viewModel.selectedProblemCategory,
                                onSelectCategory:
                                    widget.viewModel.selectProblemCategory,
                                onRefresh: () => widget.viewModel.load(
                                  forceRefresh: true,
                                  silent: hasCachedData,
                                ),
                                onViewEncounter: (encounterId) {
                                  final encounter = widget.viewModel
                                      .findEncounterById(encounterId);
                                  if (encounter != null) {
                                    _openEncounterDetail(context, encounter);
                                  }
                                },
                                hasLinkedEncounter: (encounterId) =>
                                    widget.viewModel.findEncounterById(
                                      encounterId,
                                    ) !=
                                    null,
                              ),
                              _PrescriptionsTab(
                                prescriptions: widget.viewModel.prescriptions,
                                onRefresh: () => widget.viewModel.load(
                                  forceRefresh: true,
                                  silent: hasCachedData,
                                ),
                                onCopy: (prescription) => unawaited(
                                  _copyPrescription(context, prescription),
                                ),
                                onViewEncounter: (encounterId) {
                                  final encounter = widget.viewModel
                                      .findEncounterById(encounterId);
                                  if (encounter != null) {
                                    _openEncounterDetail(context, encounter);
                                  }
                                },
                                hasLinkedEncounter: (encounterId) =>
                                    widget.viewModel.findEncounterById(
                                      encounterId,
                                    ) !=
                                    null,
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EncountersTab extends StatelessWidget {
  const _EncountersTab({
    required this.encounters,
    required this.onRefresh,
    required this.onSelectEncounter,
  });

  final List<ClinicalEncounter> encounters;
  final Future<void> Function() onRefresh;
  final ValueChanged<ClinicalEncounter> onSelectEncounter;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: encounters.isEmpty
          ? const _TabEmptyState(
              icon: Icons.medical_services_outlined,
              message: 'No hay consultas registradas.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: encounters.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final encounter = encounters[index];
                return _EncounterHistoryCard(
                  encounter: encounter,
                  onTap: () => onSelectEncounter(encounter),
                );
              },
            ),
    );
  }
}

class _DiagnosesTab extends StatelessWidget {
  const _DiagnosesTab({
    required this.problems,
    required this.totalCount,
    required this.selectedCategory,
    required this.onSelectCategory,
    required this.onRefresh,
    required this.onViewEncounter,
    required this.hasLinkedEncounter,
  });

  final List<MedicalProblem> problems;
  final int totalCount;
  final MedicalProblemCategory? selectedCategory;
  final ValueChanged<MedicalProblemCategory?> onSelectCategory;
  final Future<void> Function() onRefresh;
  final ValueChanged<String> onViewEncounter;
  final bool Function(String encounterId) hasLinkedEncounter;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _CategoryFilterChip(
                label: 'Todos',
                selected: selectedCategory == null,
                onTap: () => onSelectCategory(null),
              ),
              const SizedBox(width: 8),
              for (final category in MedicalProblemCategory.values) ...[
                _CategoryFilterChip(
                  label: category.label,
                  selected: selectedCategory == category,
                  onTap: () => onSelectCategory(category),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: problems.isEmpty
                ? _TabEmptyState(
                    icon: Icons.health_and_safety_outlined,
                    message: totalCount == 0
                        ? 'No hay diagnósticos registrados.'
                        : 'No hay diagnósticos para el filtro seleccionado.',
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: problems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final problem = problems[index];
                      final encounterId = problem.encounterId;
                      final canOpenEncounter =
                          encounterId != null &&
                          hasLinkedEncounter(encounterId);
                      return _DiagnosisHistoryCard(
                        problem: problem,
                        onViewEncounter: canOpenEncounter
                            ? () => onViewEncounter(encounterId)
                            : null,
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _PrescriptionsTab extends StatelessWidget {
  const _PrescriptionsTab({
    required this.prescriptions,
    required this.onRefresh,
    required this.onCopy,
    required this.onViewEncounter,
    required this.hasLinkedEncounter,
  });

  final List<ClinicalPrescription> prescriptions;
  final Future<void> Function() onRefresh;
  final ValueChanged<ClinicalPrescription> onCopy;
  final ValueChanged<String> onViewEncounter;
  final bool Function(String encounterId) hasLinkedEncounter;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: prescriptions.isEmpty
          ? const _TabEmptyState(
              icon: Icons.medication_outlined,
              message: 'No hay indicaciones médicas registradas.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: prescriptions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final prescription = prescriptions[index];
                final canOpenEncounter =
                    prescription.encounterId.isNotEmpty &&
                    hasLinkedEncounter(prescription.encounterId);
                return _PrescriptionHistoryCard(
                  prescription: prescription,
                  onCopy: () => onCopy(prescription),
                  onViewEncounter: canOpenEncounter
                      ? () => onViewEncounter(prescription.encounterId)
                      : null,
                );
              },
            ),
    );
  }
}

class _TabEmptyState extends StatelessWidget {
  const _TabEmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 100),
        Center(
          child: Column(
            children: [
              Icon(icon, size: 32, color: AppColors.slate400),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.slate500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.skybrand700 : AppColors.slate600,
        ),
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.skybrand100,
      backgroundColor: AppColors.slate50,
      side: BorderSide(
        color: selected ? AppColors.skybrand600 : AppColors.slate200,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _EncounterHistoryCard extends StatelessWidget {
  const _EncounterHistoryCard({required this.encounter, required this.onTap});

  final ClinicalEncounter encounter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = encounter.reason.trim().isNotEmpty
        ? encounter.reason.trim()
        : 'Consulta Médica';
    final formattedDate = _formatShortDate(encounter.date);

    return Material(
      color: AppColors.slate50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.skybrand100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.medical_services_outlined,
                  color: AppColors.skybrand600,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${encounter.doctorName} • ${encounter.specialty} • $formattedDate',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.slate500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (encounter.hasVitals ||
                        encounter.soap.assessment.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (encounter.hasVitals)
                            _InfoBadge(
                              label: encounter.vitals.bloodPressureFormatted,
                              color: AppColors.rose600,
                              backgroundColor: AppColors.rose50,
                            ),
                          if (encounter.soap.assessment.trim().isNotEmpty)
                            _InfoBadge(
                              label: encounter.soap.assessment.trim(),
                              color: AppColors.skybrand700,
                              backgroundColor: AppColors.skybrand50,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onTap,
                child: const Text(
                  'Ver detalle',
                  style: TextStyle(
                    color: AppColors.skybrand600,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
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

class _DiagnosisHistoryCard extends StatelessWidget {
  const _DiagnosisHistoryCard({required this.problem, this.onViewEncounter});

  final MedicalProblem problem;
  final VoidCallback? onViewEncounter;

  @override
  Widget build(BuildContext context) {
    final (Color tagBg, Color tagColor) = switch (problem.category) {
      MedicalProblemCategory.acute => (AppColors.rose50, AppColors.rose600),
      MedicalProblemCategory.chronic => (
        AppColors.skybrand50,
        AppColors.skybrand700,
      ),
      MedicalProblemCategory.history => (
        AppColors.slate100,
        AppColors.slate600,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: problem.isActive
                      ? AppColors.emerald500
                      : AppColors.slate400,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  problem.title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.slate800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tagBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  problem.category.label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: tagColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Desde ${_formatShortDate(problem.diagnosisDate)} • ${problem.isActive ? 'Activo' : 'Inactivo'}',
                style: const TextStyle(fontSize: 10, color: AppColors.slate500),
              ),
              if (onViewEncounter != null)
                TextButton(
                  onPressed: onViewEncounter,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text(
                    'Ver consulta',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.skybrand600,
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

class _PrescriptionHistoryCard extends StatelessWidget {
  const _PrescriptionHistoryCard({
    required this.prescription,
    required this.onCopy,
    this.onViewEncounter,
  });

  final ClinicalPrescription prescription;
  final VoidCallback onCopy;
  final VoidCallback? onViewEncounter;

  @override
  Widget build(BuildContext context) {
    final title = prescription.reasonForVisit.isNotEmpty
        ? prescription.reasonForVisit
        : 'Indicaciones médicas';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.emerald100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.medication_rounded,
                  color: AppColors.emerald600,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${prescription.practitionerName} • ${_formatShortDate(prescription.date)}',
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
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.slate100),
            ),
            child: Text(
              prescription.planInstructions,
              style: const TextStyle(fontSize: 11, color: AppColors.slate700),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.emerald600,
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (onViewEncounter != null) ...[
                const SizedBox(width: 6),
                TextButton(
                  onPressed: onViewEncounter,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.skybrand600,
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  child: const Text('Ver consulta'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _EncounterDetailSheet extends StatelessWidget {
  const _EncounterDetailSheet({required this.encounter});

  final ClinicalEncounter encounter;

  @override
  Widget build(BuildContext context) {
    final reason = encounter.reason.trim().isNotEmpty
        ? encounter.reason.trim()
        : 'Consulta Médica';

    return ModalEscapeWrapper(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Detalle de Consulta',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.slate800,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.slate500,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const Divider(color: AppColors.slate100),
              const SizedBox(height: 8),
              Text(
                reason,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.slate800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${encounter.doctorName} • ${encounter.specialty} • ${_formatShortDate(encounter.date)}',
                style: const TextStyle(fontSize: 11, color: AppColors.slate500),
              ),
              const SizedBox(height: 16),
              const Text(
                'SIGNOS VITALES',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate400,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              if (encounter.hasVitals)
                Row(
                  children: [
                    _DetailVitalBox(
                      label: 'Presión Arterial',
                      value: encounter.vitals.bloodPressureFormatted,
                      color: AppColors.rose600,
                      backgroundColor: AppColors.rose50,
                    ),
                    const SizedBox(width: 8),
                    _DetailVitalBox(
                      label: 'Peso',
                      value: encounter.vitals.weightFormatted,
                      color: AppColors.skybrand700,
                      backgroundColor: AppColors.skybrand50,
                    ),
                    const SizedBox(width: 8),
                    _DetailVitalBox(
                      label: 'Temperatura',
                      value: encounter.vitals.temperatureFormatted,
                      color: AppColors.emerald600,
                      backgroundColor: AppColors.emerald50,
                    ),
                  ],
                )
              else
                const Text(
                  'Sin signos vitales registrados en esta consulta.',
                  style: TextStyle(fontSize: 11, color: AppColors.slate500),
                ),
              const SizedBox(height: 16),
              const Text(
                'EVOLUCIÓN CLÍNICA (SOAP)',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate400,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              if (!encounter.hasSoap)
                const Text(
                  'Evolución clínica pendiente de registro.',
                  style: TextStyle(fontSize: 11, color: AppColors.slate500),
                )
              else ...[
                if (encounter.soap.subjective.trim().isNotEmpty)
                  _SoapSection(
                    label: 'Subjetivo',
                    content: encounter.soap.subjective.trim(),
                  ),
                if (encounter.soap.objective.trim().isNotEmpty)
                  _SoapSection(
                    label: 'Objetivo',
                    content: encounter.soap.objective.trim(),
                  ),
                if (encounter.soap.assessment.trim().isNotEmpty)
                  _SoapSection(
                    label: 'Apreciación / Diagnóstico',
                    content: encounter.soap.assessment.trim(),
                  ),
                if (encounter.soap.plan.trim().isNotEmpty)
                  _SoapSection(
                    label: 'Plan / Indicaciones',
                    content: encounter.soap.plan.trim(),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailVitalBox extends StatelessWidget {
  const _DetailVitalBox({
    required this.label,
    required this.value,
    required this.color,
    required this.backgroundColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withAlpha(50)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 9, color: AppColors.slate500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SoapSection extends StatelessWidget {
  const _SoapSection({required this.label, required this.content});

  final String label;
  final String content;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: AppColors.slate600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            content,
            style: const TextStyle(fontSize: 11, color: AppColors.slate800),
          ),
        ],
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.label,
    required this.color,
    required this.backgroundColor,
  });

  final String label;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

String _formatShortDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
