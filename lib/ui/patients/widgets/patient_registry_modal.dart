import 'package:flutter/material.dart';

import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/birth_date_validator.dart';
import '../../core/utils/dni_validator.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/widgets/modal_error_state.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../../core/widgets/modal_sheet_header.dart';
import '../view_models/patient_registry_view_model.dart';

/// Administrative screen/modal for searching and registering patients in the directory.
///
/// Adaptively and responsively optimized for desktop web workstations
/// and mobile/tablet devices.
class PatientRegistryModal extends StatefulWidget {
  /// Creates a [PatientRegistryModal] connected to its [viewModel].
  const PatientRegistryModal({
    super.key,
    required this.viewModel,
    this.initialShowRegistrationForm = false,
  });

  /// ViewModel managing directory state and patient registration.
  final PatientRegistryViewModel viewModel;

  /// Determines whether the modal opens directly on the registration form.
  final bool initialShowRegistrationForm;

  /// Fraction of viewport height occupied by the modal container.
  static const modalHeightFactor = 0.92;

  /// Maximum container width on desktop monitors (Material 3).
  static const maxDesktopWidth = 920.0;

  @override
  State<PatientRegistryModal> createState() => _PatientRegistryModalState();
}

class _PatientRegistryModalState extends State<PatientRegistryModal> {
  late final TextEditingController _searchController;
  late bool _showRegistrationForm;
  Patient? _editingPatient;

  @override
  void initState() {
    super.initState();
    _showRegistrationForm = widget.initialShowRegistrationForm;
    _searchController = TextEditingController(
      text: widget.viewModel.searchQuery,
    );
    if (widget.viewModel.status == LoadingStatus.initial) {
      widget.viewModel.load();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleViewMode() {
    widget.viewModel.resetDniValidation();
    setState(() {
      _showRegistrationForm = !_showRegistrationForm;
      _editingPatient = null;
    });
  }

  void _editPatient(Patient patient) {
    widget.viewModel.resetDniValidation();
    setState(() {
      _editingPatient = patient;
      _showRegistrationForm = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final filteredPatients = widget.viewModel.filteredPatients;

        return ModalEscapeWrapper(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: PatientRegistryModal.maxDesktopWidth,
              ),
              child: Container(
                height: screenHeight * PatientRegistryModal.modalHeightFactor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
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
                      title: 'Padrón de Pacientes',
                      subtitle: 'Gestión Administrativa: Búsqueda y Alta de Pacientes',
                      icon: Icons.people_alt_outlined,
                      onClose: () => Navigator.pop(context),
                      actions: [
                        FilledButton.icon(
                          onPressed: _toggleViewMode,
                          icon: Icon(
                            _showRegistrationForm
                                ? Icons.list_alt_rounded
                                : Icons.person_add_alt_1_rounded,
                            size: 16,
                          ),
                          label: Text(
                            _showRegistrationForm
                                ? (_editingPatient != null
                                      ? 'Cancelar edición'
                                      : 'Ver Padrón')
                                : 'Nuevo Paciente',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.skybrand600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _RegistryKpiSummary(
                      totalCount: widget.viewModel.totalPatientsCount,
                      filteredCount: filteredPatients.length,
                      plansCount: widget.viewModel.availablePlans.length,
                    ),
                    const SizedBox(height: 12),
                    if (_showRegistrationForm)
                      Expanded(
                        child: PatientRegistrationForm(
                          initialPatient: _editingPatient,
                          isEditing: _editingPatient != null,
                          isSubmitting: widget.viewModel.isRegistering,
                          onDniChanged: widget.viewModel.validateDniInRealTime,
                          onCancel: _toggleViewMode,
                          onSubmit:
                              ({
                                required firstName,
                                required lastName,
                                required dni,
                                required birthDate,
                                required sex,
                                required phone,
                                required email,
                                required address,
                                required plan,
                              }) async {
                                final editingPatient = _editingPatient;
                                final ok = editingPatient == null
                                    ? await widget.viewModel.registerPatient(
                                        firstName: firstName,
                                        lastName: lastName,
                                        dni: dni,
                                        birthDate: birthDate,
                                        sex: sex,
                                        phone: phone,
                                        email: email,
                                        address: address,
                                        plan: plan,
                                      )
                                    : await widget.viewModel.updatePatient(
                                        patientId: editingPatient.id,
                                        firstName: firstName,
                                        lastName: lastName,
                                        dni: dni,
                                        birthDate: birthDate,
                                        sex: sex,
                                        phone: phone,
                                        email: email,
                                        address: address,
                                        plan: plan,
                                      );

                                if (!context.mounted) return;

                                if (ok) {
                                  setState(() {
                                    _showRegistrationForm = false;
                                    _editingPatient = null;
                                  });
                                  ToastHelper.showSuccess(
                                    context,
                                    editingPatient == null
                                        ? 'Paciente registrado en el padrón correctamente'
                                        : 'Paciente actualizado correctamente',
                                  );
                                } else {
                                  ToastHelper.showError(
                                    context,
                                    widget.viewModel.errorMessage ??
                                        'Error al registrar paciente',
                                  );
                                }
                              },
                        ),
                      )
                    else ...[
                      _RegistrySearchField(
                        controller: _searchController,
                        onChanged: widget.viewModel.setSearchQuery,
                        onClear: () {
                          _searchController.clear();
                          widget.viewModel.setSearchQuery('');
                        },
                      ),
                      const SizedBox(height: 8),
                      _RegistryPlanFilterChips(
                        plans: widget.viewModel.availablePlans,
                        selectedPlan: widget.viewModel.selectedPlanFilter,
                        onPlanSelected: widget.viewModel.filterByPlan,
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child:
                            widget.viewModel.status == LoadingStatus.loading &&
                                widget.viewModel.patients.isEmpty
                            ? const Center(child: CircularProgressIndicator())
                            : widget.viewModel.status == LoadingStatus.error &&
                                  widget.viewModel.patients.isEmpty
                            ? ModalErrorState(
                                message:
                                    widget.viewModel.errorMessage ??
                                    'No se pudo cargar el padrón de pacientes.',
                                onRetry: widget.viewModel.load,
                              )
                            : filteredPatients.isEmpty
                            ? _RegistryEmptyState(
                                onResetFilters: () {
                                  _searchController.clear();
                                  widget.viewModel.clearFilters();
                                },
                              )
                            : ListView.separated(
                                itemCount: filteredPatients.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final patient = filteredPatients[index];
                                  return _PatientRegistryCard(
                                    patient: patient,
                                    onEdit: () => _editPatient(patient),
                                  );
                                },
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RegistryKpiSummary extends StatelessWidget {
  const _RegistryKpiSummary({
    required this.totalCount,
    required this.filteredCount,
    required this.plansCount,
  });

  final int totalCount;
  final int filteredCount;
  final int plansCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _RegistryKpiCard(
            label: 'Pacientes en Padrón',
            value: totalCount.toString(),
            color: AppColors.skybrand600,
            bgColor: AppColors.skybrand50,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _RegistryKpiCard(
            label: 'Resultados',
            value: filteredCount.toString(),
            color: AppColors.emerald600,
            bgColor: AppColors.emerald50,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _RegistryKpiCard(
            label: 'Coberturas',
            value: plansCount.toString(),
            color: AppColors.skybrand700,
            bgColor: AppColors.skybrand100,
          ),
        ),
      ],
    );
  }
}

class _RegistryKpiCard extends StatelessWidget {
  const _RegistryKpiCard({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.slate600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RegistrySearchField extends StatelessWidget {
  const _RegistrySearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13, color: AppColors.slate800),
      decoration: InputDecoration(
        hintText: 'Buscar paciente por DNI, nombre, correo o teléfono...',
        hintStyle: const TextStyle(fontSize: 12, color: AppColors.slate400),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.slate400,
          size: 20,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                onPressed: onClear,
                icon: const Icon(
                  Icons.clear_rounded,
                  color: AppColors.slate400,
                  size: 18,
                ),
              )
            : null,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
      ),
    );
  }
}

class _RegistryPlanFilterChips extends StatelessWidget {
  const _RegistryPlanFilterChips({
    required this.plans,
    required this.selectedPlan,
    required this.onPlanSelected,
  });

  final List<String> plans;
  final String? selectedPlan;
  final ValueChanged<String?> onPlanSelected;

  @override
  Widget build(BuildContext context) {
    final allOptions = ['Todos', ...plans];

    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: allOptions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final plan = allOptions[index];
          final isSelected =
              (plan == 'Todos' && selectedPlan == null) || plan == selectedPlan;

          return ChoiceChip(
            label: Text(
              plan,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : AppColors.slate700,
              ),
            ),
            selected: isSelected,
            selectedColor: AppColors.skybrand600,
            backgroundColor: AppColors.slate100,
            showCheckmark: false,
            onSelected: (_) => onPlanSelected(plan),
          );
        },
      ),
    );
  }
}

class _PatientRegistryCard extends StatelessWidget {
  const _PatientRegistryCard({required this.patient, required this.onEdit});

  final Patient patient;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patient.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patient.email.isNotEmpty
                          ? patient.email
                          : 'Sin correo registrado',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
              if (patient.plan.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.skybrand50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.skybrand100),
                  ),
                  child: Text(
                    patient.plan,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: AppColors.skybrand700,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Editar paciente',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _PatientRegistryInfoBadge(
                icon: Icons.badge_outlined,
                label: 'DNI: ${patient.dni}',
              ),
              if (patient.birthDate.isNotEmpty)
                _PatientRegistryInfoBadge(
                  icon: Icons.cake_outlined,
                  label: 'Nac.: ${patient.birthDate}',
                ),
              if (patient.sex.isNotEmpty)
                _PatientRegistryInfoBadge(
                  icon: Icons.person_outline,
                  label: patient.sex,
                ),
              if (patient.phone.isNotEmpty)
                _PatientRegistryInfoBadge(
                  icon: Icons.phone_outlined,
                  label: patient.phone,
                ),
              if (patient.address.isNotEmpty)
                _PatientRegistryInfoBadge(
                  icon: Icons.location_on_outlined,
                  label: patient.address,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PatientRegistryInfoBadge extends StatelessWidget {
  const _PatientRegistryInfoBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.skybrand600),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.slate700,
          ),
        ),
      ],
    );
  }
}

class _RegistryEmptyState extends StatelessWidget {
  const _RegistryEmptyState({required this.onResetFilters});

  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.person_search_rounded,
            size: 44,
            color: AppColors.slate400,
          ),
          const SizedBox(height: 10),
          const Text(
            'No se encontraron pacientes en el padrón',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.slate700,
            ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: onResetFilters,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Restablecer Búsqueda'),
          ),
        ],
      ),
    );
  }
}

/// Callback for structured submission of the patient registration form.
typedef PatientRegistrationSubmitCallback = Future<void> Function({
  required String firstName,
  required String lastName,
  required String dni,
  required String birthDate,
  required String sex,
  required String phone,
  required String email,
  required String address,
  required String plan,
});

/// Administrative form to register or edit a patient in the directory.
class PatientRegistrationForm extends StatefulWidget {
  /// Creates a [PatientRegistrationForm] instance.
  const PatientRegistrationForm({
    super.key,
    this.initialPatient,
    this.isEditing = false,
    required this.isSubmitting,
    required this.onCancel,
    required this.onSubmit,
    this.onDniChanged,
  });

  /// Patient being edited; null when creating a new record.
  final Patient? initialPatient;

  /// Whether the form is editing an existing record.
  final bool isEditing;

  /// Whether registration or update is currently in progress.
  final bool isSubmitting;

  /// Callback invoked when cancelling registration and returning to the list.
  final VoidCallback onCancel;

  /// Callback invoked when submitting the form with valid data.
  final PatientRegistrationSubmitCallback onSubmit;

  /// Optional callback invoked on every DNI field change for real-time validation.
  final ValueChanged<String>? onDniChanged;

  @override
  State<PatientRegistrationForm> createState() =>
      _PatientRegistrationFormState();
}

class _PatientRegistrationFormState extends State<PatientRegistrationForm> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _dniController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _planController = TextEditingController(text: 'Particular');

  String _selectedSex = 'Femenino';

  @override
  void initState() {
    super.initState();
    final patient = widget.initialPatient;
    if (patient == null) return;
    final nameParts = _splitFullName(patient.name);
    _firstNameController.text = nameParts.firstName;
    _lastNameController.text = nameParts.lastName;
    _dniController.text = patient.dni;
    _birthDateController.text = patient.birthDate;
    _phoneController.text = patient.phone;
    _emailController.text = patient.email;
    _addressController.text = patient.address;
    _planController.text = patient.plan;
    if (_sexOptions.contains(patient.sex)) {
      _selectedSex = patient.sex;
    } else if (patient.sex == 'Otro' || patient.sex == 'No binario') {
      _selectedSex = 'X / Otro';
    }
  }

  ({String firstName, String lastName}) _splitFullName(String fullName) {
    final tokens = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return (firstName: '', lastName: '');
    if (tokens.length == 1) return (firstName: tokens.first, lastName: '');
    return (firstName: tokens.first, lastName: tokens.sublist(1).join(' '));
  }

  static const _sexOptions = ['Femenino', 'Masculino', 'X / Otro'];
  static const _desktopBreakpoint = 600.0;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _dniController.dispose();
    _birthDateController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _planController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    await widget.onSubmit(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      dni: _dniController.text,
      birthDate: _birthDateController.text,
      sex: _selectedSex,
      phone: _phoneController.text,
      email: _emailController.text,
      address: _addressController.text,
      plan: _planController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= _desktopBreakpoint;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.isEditing
                              ? 'Editar Paciente del Padrón'
                              : 'Alta de Nuevo Paciente en el Padrón',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.slate800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _FirstNameField(
                                  controller: _firstNameController,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _LastNameField(
                                  controller: _lastNameController,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _FirstNameField(controller: _firstNameController),
                          const SizedBox(height: 10),
                          _LastNameField(controller: _lastNameController),
                        ],
                        const SizedBox(height: 10),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _DniField(
                                  controller: _dniController,
                                  onChanged: widget.onDniChanged,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _BirthDateField(
                                  controller: _birthDateController,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _DniField(
                            controller: _dniController,
                            onChanged: widget.onDniChanged,
                          ),
                          const SizedBox(height: 10),
                          _BirthDateField(controller: _birthDateController),
                        ],
                        const SizedBox(height: 10),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _SexDropdownField(
                                  selectedSex: _selectedSex,
                                  options: _sexOptions,
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _selectedSex = val);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _PhoneField(
                                  controller: _phoneController,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _SexDropdownField(
                            selectedSex: _selectedSex,
                            options: _sexOptions,
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedSex = val);
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          _PhoneField(controller: _phoneController),
                        ],
                        const SizedBox(height: 10),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _EmailField(
                                  controller: _emailController,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _AddressField(
                                  controller: _addressController,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _EmailField(controller: _emailController),
                          const SizedBox(height: 10),
                          _AddressField(controller: _addressController),
                        ],
                        const SizedBox(height: 10),
                        _PlanField(controller: _planController),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: widget.isSubmitting ? null : widget.onCancel,
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: widget.isSubmitting ? null : _handleSave,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(
                        widget.isEditing
                            ? 'Guardar Cambios'
                            : 'Registrar Paciente',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.emerald600,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FirstNameField extends StatelessWidget {
  const _FirstNameField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(
        labelText: 'Nombre',
        prefixIcon: Icon(Icons.person_outline, size: 18),
        isDense: true,
      ),
      validator: (value) {
        final trimmed = value?.trim() ?? '';
        if (trimmed.isEmpty) return 'Ingrese el nombre';
        if (trimmed.length < 2) {
          return 'El nombre debe tener al menos 2 caracteres';
        }
        return null;
      },
    );
  }
}

class _LastNameField extends StatelessWidget {
  const _LastNameField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(
        labelText: 'Apellido',
        prefixIcon: Icon(Icons.person_outline, size: 18),
        isDense: true,
      ),
      validator: (value) {
        final trimmed = value?.trim() ?? '';
        if (trimmed.isEmpty) return 'Ingrese el apellido';
        if (trimmed.length < 2) {
          return 'El apellido debe tener al menos 2 caracteres';
        }
        return null;
      },
    );
  }
}

class _DniField extends StatelessWidget {
  const _DniField({required this.controller, this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasInput = value.text.trim().isNotEmpty;
        final isDniValid = hasInput && DniValidator.isValid(value.text);

        return TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: 'DNI',
            hintText: 'Ej: 38492102 o 38.492.102',
            prefixIcon: const Icon(Icons.badge_outlined, size: 18),
            suffixIcon: hasInput
                ? Icon(
                    isDniValid
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    color: isDniValid
                        ? AppColors.emerald600
                        : AppColors.rose600,
                    size: 18,
                  )
                : null,
            isDense: true,
          ),
          validator: DniValidator.validate,
        );
      },
    );
  }
}

class _BirthDateField extends StatelessWidget {
  const _BirthDateField({required this.controller});

  final TextEditingController controller;

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final initial =
        BirthDateValidator.parse(controller.text, now: now) ??
        DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(BirthDateValidator.minYear),
      lastDate: now,
    );
    if (picked != null) {
      controller.text = BirthDateValidator.formatDisplay(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.datetime,
      decoration: InputDecoration(
        labelText: 'Fecha de Nacimiento (DD/MM/AAAA)',
        hintText: 'Ej: 10/05/2004',
        prefixIcon: const Icon(Icons.cake_outlined, size: 18),
        suffixIcon: IconButton(
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          tooltip: 'Seleccionar fecha',
          onPressed: () => _pickDate(context),
        ),
        isDense: true,
      ),
      validator: BirthDateValidator.validate,
    );
  }
}

class _SexDropdownField extends StatelessWidget {
  const _SexDropdownField({
    required this.selectedSex,
    required this.options,
    required this.onChanged,
  });

  final String selectedSex;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: selectedSex,
      decoration: const InputDecoration(
        labelText: 'Sexo',
        prefixIcon: Icon(Icons.wc_rounded, size: 18),
        isDense: true,
      ),
      items: options
          .map((sex) => DropdownMenuItem(value: sex, child: Text(sex)))
          .toList(),
      onChanged: onChanged,
    );
  }
}

class _PhoneField extends StatelessWidget {
  const _PhoneField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      decoration: const InputDecoration(
        labelText: 'Teléfono de Contacto',
        prefixIcon: Icon(Icons.phone_outlined, size: 18),
        isDense: true,
      ),
      validator: (value) => (value == null || value.trim().isEmpty)
          ? 'Ingrese el teléfono'
          : null,
    );
  }
}

class _EmailField extends StatelessWidget {
  const _EmailField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      decoration: const InputDecoration(
        labelText: 'Correo Electrónico',
        prefixIcon: Icon(Icons.email_outlined, size: 18),
        isDense: true,
      ),
      validator: (value) {
        final trimmed = value?.trim() ?? '';
        if (trimmed.isEmpty) return 'Ingrese el correo electrónico';
        if (!trimmed.contains('@') || !trimmed.contains('.')) {
          return 'Ingrese un correo electrónico válido';
        }
        return null;
      },
    );
  }
}

class _AddressField extends StatelessWidget {
  const _AddressField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: const InputDecoration(
        labelText: 'Domicilio',
        prefixIcon: Icon(Icons.location_on_outlined, size: 18),
        isDense: true,
      ),
    );
  }
}

class _PlanField extends StatelessWidget {
  const _PlanField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: const InputDecoration(
        labelText: 'Obra Social / Plan',
        prefixIcon: Icon(Icons.medical_information_outlined, size: 18),
        isDense: true,
      ),
    );
  }
}
