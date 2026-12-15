import 'package:flutter/material.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/clinical_encounter.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/view_models/connectivity_view_model.dart';
import '../../core/widgets/offline_banner.dart';
import '../view_models/clinical_encounter_view_model.dart';
import 'form_soap_widget.dart';
import 'form_vitals_widget.dart';
import 'health_staff_section_card.dart';
import 'medical_problems_widget.dart';
import 'patient_history_context_card.dart';

/// Screen for recording a clinical encounter, vitals, SOAP notes, and diagnoses.
class ClinicalEncounterScreen extends StatefulWidget {
  const ClinicalEncounterScreen({
    super.key,
    required this.viewModel,
    required this.appointment,
    required this.patient,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    this.connectivityViewModel,
    this.appCapabilities,
  });

  final ClinicalEncounterViewModel viewModel;
  final Appointment appointment;
  final Patient patient;
  final String doctorId;
  final String doctorName;
  final String specialty;
  final ConnectivityViewModel? connectivityViewModel;
  final AppCapabilities? appCapabilities;

  @override
  State<ClinicalEncounterScreen> createState() =>
      _ClinicalEncounterScreenState();
}

class _ClinicalEncounterScreenState extends State<ClinicalEncounterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  final _systolicController = TextEditingController();
  final _diastolicController = TextEditingController();
  final _weightController = TextEditingController();
  final _temperatureController = TextEditingController();
  final _subjectiveController = TextEditingController();
  final _objectiveController = TextEditingController();
  final _assessmentController = TextEditingController();
  final _planController = TextEditingController();
  late final ConnectivityViewModel _connectivityViewModel;
  bool _ownsConnectivityViewModel = false;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _reasonController.text = widget.appointment.reason;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.viewModel.loadContext(patientId: widget.patient.id);
      }
    });
    _loadDraft();

    if (widget.connectivityViewModel != null) {
      _connectivityViewModel = widget.connectivityViewModel!;
    } else {
      _ownsConnectivityViewModel = true;
      _connectivityViewModel = ConnectivityViewModel(
        capabilities: widget.appCapabilities ?? AppCapabilities(),
      );
    }

    _lifecycleListener = AppLifecycleListener(
      onHide: () {
        _saveDraft(showConfirmation: false);
      },
      onResume: () {
        widget.viewModel.reconcilePendingEncounters();
      },
    );
  }

  String get _draftKey => widget.appointment.id.isNotEmpty
      ? widget.appointment.id
      : 'walkin_${widget.patient.id}';

  Future<void> _saveDraft({bool showConfirmation = true}) async {
    final vitals = FormVitals(
      systolicPressure: int.tryParse(_systolicController.text) ?? 120,
      diastolicPressure: int.tryParse(_diastolicController.text) ?? 80,
      weight:
          double.tryParse(_weightController.text.replaceAll(',', '.')) ?? 70.0,
      temperature:
          double.tryParse(_temperatureController.text.replaceAll(',', '.')) ??
          36.5,
    );
    final soap = FormSoap(
      subjective: _subjectiveController.text,
      objective: _objectiveController.text,
      assessment: _assessmentController.text,
      plan: _planController.text,
    );
    await widget.viewModel.saveDraft(
      appointmentId: _draftKey,
      patientId: widget.patient.id,
      reason: _reasonController.text,
      vitals: vitals,
      soap: soap,
    );
    if (showConfirmation && mounted) {
      ToastHelper.showInfo(
        context,
        'Borrador guardado. Puedes continuar más tarde.',
      );
    }
  }

  Future<void> _loadDraft() async {
    final draft = await widget.viewModel.loadDraft(_draftKey);
    if (draft != null && mounted) {
      if (draft.reason.isNotEmpty) {
        _reasonController.text = draft.reason;
      }
      _systolicController.text = draft.vitals.systolicPressure.toString();
      _diastolicController.text = draft.vitals.diastolicPressure.toString();
      _weightController.text = draft.vitals.weight.toString();
      _temperatureController.text = draft.vitals.temperature.toString();
      _subjectiveController.text = draft.soap.subjective;
      _objectiveController.text = draft.soap.objective;
      _assessmentController.text = draft.soap.assessment;
      _planController.text = draft.soap.plan;
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    if (_ownsConnectivityViewModel) {
      _connectivityViewModel.dispose();
    }
    _reasonController.dispose();
    _systolicController.dispose();
    _diastolicController.dispose();
    _weightController.dispose();
    _temperatureController.dispose();
    _subjectiveController.dispose();
    _objectiveController.dispose();
    _assessmentController.dispose();
    _planController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWalkIn = widget.appointment.id.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Atención · ${widget.patient.name}'),
            Text(
              isWalkIn
                  ? 'Consulta espontánea · ${widget.specialty}'
                  : '${widget.appointment.office} · ${widget.appointment.dateTime}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.slate500,
              ),
            ),
          ],
        ),
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            widget.viewModel,
            _connectivityViewModel,
          ]),
          builder: (context, _) => FocusTraversalGroup(
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  OfflineBanner(
                    viewModel: _connectivityViewModel,
                    hasCachedData: true,
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isSplitView = constraints.maxWidth >= 840;
                        if (isSplitView) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 350,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    16,
                                    10,
                                    20,
                                  ),
                                  child: Column(
                                    children: [
                                      _PatientContextCard(
                                        patient: widget.patient,
                                      ),
                                      const SizedBox(height: 16),
                                      PatientHistoryContextCard(
                                        viewModel: widget.viewModel,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const VerticalDivider(width: 1),
                              Expanded(
                                child: ListView(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    16,
                                    20,
                                    20,
                                  ),
                                  children: _buildEncounterFormSections(),
                                ),
                              ),
                            ],
                          );
                        }
                        return ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            _PatientContextCard(patient: widget.patient),
                            const SizedBox(height: 16),
                            PatientHistoryContextCard(
                              viewModel: widget.viewModel,
                            ),
                            const SizedBox(height: 16),
                            ..._buildEncounterFormSections(),
                          ],
                        );
                      },
                    ),
                  ),
                  _EncounterActionFooter(
                    viewModel: widget.viewModel,
                    canPerformMutations:
                        _connectivityViewModel.canPerformMutations,
                    onSaveDraft: _saveDraft,
                    onSaveEncounter: _saveEncounter,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildEncounterFormSections() => [
    HealthStaffSectionCard(
      title: 'Motivo de consulta',
      icon: Icons.chat_bubble_outline_rounded,
      child: TextFormField(
        controller: _reasonController,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Motivo principal'),
        validator: (value) => value == null || value.trim().isEmpty
            ? 'Ingresa el motivo de consulta.'
            : null,
      ),
    ),
    const SizedBox(height: 16),
    FormVitalsWidget(
      systolicController: _systolicController,
      diastolicController: _diastolicController,
      weightController: _weightController,
      temperatureController: _temperatureController,
    ),
    const SizedBox(height: 16),
    FormSoapWidget(
      subjectiveController: _subjectiveController,
      objectiveController: _objectiveController,
      assessmentController: _assessmentController,
      planController: _planController,
    ),
    const SizedBox(height: 16),
    MedicalProblemsWidget(
      viewModel: widget.viewModel,
      patientId: widget.patient.id,
    ),
  ];

  Future<void> _saveEncounter() async {
    if (!_formKey.currentState!.validate()) return;
    final vitals = FormVitals(
      systolicPressure: int.parse(_systolicController.text),
      diastolicPressure: int.parse(_diastolicController.text),
      weight: double.parse(_weightController.text.replaceAll(',', '.')),
      temperature: double.parse(
        _temperatureController.text.replaceAll(',', '.'),
      ),
    );
    final soap = FormSoap(
      subjective: _subjectiveController.text,
      objective: _objectiveController.text,
      assessment: _assessmentController.text,
      plan: _planController.text,
    );
    final saved = await widget.viewModel.saveEncounter(
      patientId: widget.patient.id,
      professionalId: widget.doctorId,
      doctorName: widget.doctorName,
      specialty: widget.specialty,
      appointmentId: widget.appointment.id,
      reason: _reasonController.text,
      vitals: vitals,
      soap: soap,
    );
    if (!mounted) return;
    if (saved) {
      await widget.viewModel.clearDraft(_draftKey);
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
        return;
      }
      ToastHelper.showSuccess(context, 'Encuentro registrado en esta sesión.');
    }
  }
}

class _EncounterActionFooter extends StatelessWidget {
  const _EncounterActionFooter({
    required this.viewModel,
    required this.canPerformMutations,
    required this.onSaveDraft,
    required this.onSaveEncounter,
  });

  final ClinicalEncounterViewModel viewModel;
  final bool canPerformMutations;
  final VoidCallback onSaveDraft;
  final VoidCallback onSaveEncounter;

  @override
  Widget build(BuildContext context) {
    final isLoading = viewModel.status == LoadingStatus.loading;
    final pendingCount = viewModel.pendingProblems.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.slate200)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (viewModel.errorMessage != null) ...[
            Text(
              viewModel.errorMessage!,
              style: const TextStyle(
                color: AppColors.rose600,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                pendingCount == 0
                    ? 'Completa los signos y evolución SOAP para cerrar la consulta.'
                    : '$pendingCount ${pendingCount == 1 ? 'diagnóstico listo' : 'diagnósticos listos'} para vincular.',
                style: const TextStyle(fontSize: 12, color: AppColors.slate500),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : onSaveDraft,
                    icon: const Icon(Icons.drafts_outlined),
                    label: const Text('Guardar borrador'),
                  ),
                  FilledButton.icon(
                    onPressed: (!canPerformMutations || isLoading)
                        ? null
                        : onSaveEncounter,
                    icon: isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('Registrar encuentro'),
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

class _PatientContextCard extends StatelessWidget {
  const _PatientContextCard({required this.patient});

  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final age = patient.ageLabel();
    final sex = patient.sex.trim();

    return HealthStaffSectionCard(
      title: 'Datos del paciente',
      icon: Icons.person_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            patient.name,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.slate800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (age != null) _DemographicBadge(label: age),
              if (sex.isNotEmpty) _DemographicBadge(label: sex),
              _DemographicBadge(label: 'DNI ${patient.dni}'),
              _DemographicBadge(
                label: patient.plan.isEmpty ? 'Particular' : patient.plan,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Teléfono: ${patient.phone.isEmpty ? 'No informado' : patient.phone}',
            style: const TextStyle(fontSize: 12, color: AppColors.slate600),
          ),
        ],
      ),
    );
  }
}

class _DemographicBadge extends StatelessWidget {
  const _DemographicBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.slate100,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.slate700,
      ),
    ),
  );
}
