import 'package:flutter/material.dart';

import '../../../domain/models/doctor.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/widgets/modal_error_state.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../../core/widgets/modal_sheet_header.dart';
import '../view_models/doctor_directory_view_model.dart';

class DoctorDirectoryModal extends StatefulWidget {
  const DoctorDirectoryModal({
    super.key,
    required this.viewModel,
    this.canPerformMutations = true,
  });

  final DoctorDirectoryViewModel viewModel;
  final bool canPerformMutations;

  @override
  State<DoctorDirectoryModal> createState() => _DoctorDirectoryModalState();
}

class _DoctorDirectoryModalState extends State<DoctorDirectoryModal> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final doctors = widget.viewModel.filteredDoctors;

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
                  title: 'Cuerpo Médico y Especialidades',
                  subtitle: 'Panel Administrativo de Profesionales',
                  icon: Icons.admin_panel_settings_rounded,
                  onClose: () => Navigator.pop(context),
                  actions: [
                    FilledButton.icon(
                      key: const Key('add_practitioner_button'),
                      onPressed: widget.canPerformMutations
                          ? () => _openPractitionerDialog(context)
                          : null,
                      icon: const Icon(
                        Icons.person_add_alt_1_outlined,
                        size: 16,
                      ),
                      label: const Text(
                        'Nuevo',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.skybrand600,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _DirectoryKpiSummary(
                  totalCount: widget.viewModel.totalDoctorsCount,
                  activeCount: widget.viewModel.activeDoctorsCount,
                  specialtiesCount: widget.viewModel.specialtiesCount,
                ),
                const SizedBox(height: 12),
                _DirectorySearchField(
                  controller: _searchController,
                  onChanged: widget.viewModel.setSearchQuery,
                  onClear: () {
                    _searchController.clear();
                    widget.viewModel.setSearchQuery('');
                  },
                ),
                const SizedBox(height: 8),
                _DirectoryFilterChips(
                  specialties: widget.viewModel.specialties,
                  selectedSpecialty: widget.viewModel.selectedSpecialty,
                  activeFilter: widget.viewModel.activeFilter,
                  onSpecialtySelected: widget.viewModel.filterBySpecialty,
                  onStatusSelected: widget.viewModel.filterByStatus,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child:
                      widget.viewModel.status == LoadingStatus.loading &&
                          widget.viewModel.doctors.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : widget.viewModel.status == LoadingStatus.error &&
                            widget.viewModel.doctors.isEmpty
                      ? ModalErrorState(
                          message:
                              widget.viewModel.errorMessage ??
                              'No se pudo cargar el directorio médico.',
                          onRetry: widget.viewModel.load,
                        )
                      : doctors.isEmpty
                      ? _DirectoryEmptyFeedback(
                          onClearFilters: () {
                            _searchController.clear();
                            widget.viewModel.clearFilters();
                          },
                        )
                      : ListView.separated(
                          itemCount: doctors.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final doctor = doctors[index];
                            return _DoctorDirectoryCard(
                              doctor: doctor,
                              onEdit: widget.canPerformMutations
                                  ? () => _openPractitionerDialog(
                                      context,
                                      doctor: doctor,
                                    )
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openPractitionerDialog(
    BuildContext context, {
    Doctor? doctor,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _PractitionerFormDialog(viewModel: widget.viewModel, doctor: doctor),
    );
    if (saved == true && context.mounted) {
      ToastHelper.showSuccess(
        context,
        doctor == null
            ? 'Profesional registrado correctamente.'
            : 'Datos del profesional actualizados.',
      );
    }
  }
}

class _DirectoryKpiSummary extends StatelessWidget {
  const _DirectoryKpiSummary({
    required this.totalCount,
    required this.activeCount,
    required this.specialtiesCount,
  });

  final int totalCount;
  final int activeCount;
  final int specialtiesCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _KpiMetricCard(
            label: 'Profesionales',
            value: totalCount.toString(),
            color: AppColors.skybrand600,
            bgColor: AppColors.skybrand50,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _KpiMetricCard(
            label: 'Habilitados',
            value: activeCount.toString(),
            color: AppColors.emerald600,
            bgColor: AppColors.emerald50,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _KpiMetricCard(
            label: 'Especialidades',
            value: specialtiesCount.toString(),
            color: AppColors.skybrand700,
            bgColor: AppColors.skybrand100,
          ),
        ),
      ],
    );
  }
}

class _KpiMetricCard extends StatelessWidget {
  const _KpiMetricCard({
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

class _DirectorySearchField extends StatelessWidget {
  const _DirectorySearchField({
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
      style: const TextStyle(fontSize: 12, color: AppColors.slate800),
      decoration: InputDecoration(
        hintText: 'Buscar por nombre, matrícula o especialidad...',
        hintStyle: const TextStyle(fontSize: 12, color: AppColors.slate400),
        prefixIcon: const Icon(
          Icons.search,
          size: 18,
          color: AppColors.slate500,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(
                  Icons.clear,
                  size: 16,
                  color: AppColors.slate500,
                ),
                onPressed: onClear,
              )
            : null,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}

class _DirectoryFilterChips extends StatelessWidget {
  const _DirectoryFilterChips({
    required this.specialties,
    required this.selectedSpecialty,
    required this.activeFilter,
    required this.onSpecialtySelected,
    required this.onStatusSelected,
  });

  final List<String> specialties;
  final String? selectedSpecialty;
  final bool? activeFilter;
  final ValueChanged<String?> onSpecialtySelected;
  final ValueChanged<bool?> onStatusSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _StatusFilterChip(
            label: 'Todos',
            isSelected: activeFilter == null,
            onTap: () => onStatusSelected(null),
          ),
          const SizedBox(width: 4),
          _StatusFilterChip(
            label: 'Activos',
            isSelected: activeFilter == true,
            onTap: () => onStatusSelected(true),
          ),
          const SizedBox(width: 4),
          _StatusFilterChip(
            label: 'Inactivos',
            isSelected: activeFilter == false,
            onTap: () => onStatusSelected(false),
          ),
          const SizedBox(width: 8),
          Container(width: 1, height: 20, color: AppColors.slate200),
          const SizedBox(width: 8),
          _SpecialtyFilterChip(
            label: 'Todas las especialidades',
            isSelected:
                selectedSpecialty == null || selectedSpecialty == 'Todas',
            onTap: () => onSpecialtySelected(null),
          ),
          ...specialties.map(
            (spec) => Padding(
              padding: const EdgeInsets.only(left: 4.0),
              child: _SpecialtyFilterChip(
                label: spec,
                isSelected: selectedSpecialty == spec,
                onTap: () => onSpecialtySelected(
                  selectedSpecialty == spec ? null : spec,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.slate800 : AppColors.slate100,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : AppColors.slate600,
          ),
        ),
      ),
    );
  }
}

class _SpecialtyFilterChip extends StatelessWidget {
  const _SpecialtyFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.skybrand600 : AppColors.slate50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppColors.skybrand600 : AppColors.slate200,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : AppColors.slate700,
          ),
        ),
      ),
    );
  }
}

class _DoctorDirectoryCard extends StatelessWidget {
  const _DoctorDirectoryCard({required this.doctor, this.onEdit});

  final Doctor doctor;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slate200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.network(
              doctor.photoUrl,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 48,
                height: 48,
                color: AppColors.slate200,
                child: const Icon(
                  Icons.person,
                  color: AppColors.slate400,
                  size: 28,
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StatusBadge(isActive: doctor.isActive),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Editar profesional',
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: AppColors.slate600,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: onEdit,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.skybrand100,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            size: 12,
                            color: AppColors.skybrand700,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            doctor.medicalLicense.isNotEmpty
                                ? doctor.medicalLicense
                                : 'Sin Matrícula',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.skybrand700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        doctor.branch,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.slate500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: doctor.allSpecialties.map((spec) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slate100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        spec,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: AppColors.slate700,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive ? AppColors.emerald50 : AppColors.rose50;
    final textColor = isActive ? AppColors.emerald600 : AppColors.rose600;
    final label = isActive ? 'Activo' : 'Inactivo';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: textColor),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectoryEmptyFeedback extends StatelessWidget {
  const _DirectoryEmptyFeedback({required this.onClearFilters});

  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.person_search_rounded,
            size: 48,
            color: AppColors.slate400,
          ),
          const SizedBox(height: 12),
          const Text(
            'No se encontraron profesionales',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.slate700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Prueba ajustando los criterios o términos de búsqueda.',
            style: TextStyle(fontSize: 11, color: AppColors.slate500),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: onClearFilters,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.skybrand600,
              side: const BorderSide(color: AppColors.skybrand400),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: const Text(
              'Restablecer Filtros',
              style: TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _PractitionerFormDialog extends StatefulWidget {
  const _PractitionerFormDialog({required this.viewModel, this.doctor});

  final DoctorDirectoryViewModel viewModel;
  final Doctor? doctor;

  @override
  State<_PractitionerFormDialog> createState() =>
      _PractitionerFormDialogState();
}

class _PractitionerFormDialogState extends State<_PractitionerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _licenseController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final TextEditingController _specialtiesController;
  late bool _isActive;

  bool get _isEditing => widget.doctor != null;

  @override
  void initState() {
    super.initState();
    final doctor = widget.doctor;
    final nameParts = _splitName(doctor?.name ?? '');
    _firstNameController = TextEditingController(text: nameParts.firstName);
    _lastNameController = TextEditingController(text: nameParts.lastName);
    _licenseController = TextEditingController(
      text: doctor?.medicalLicense ?? '',
    );
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    _specialtiesController = TextEditingController(
      text: doctor?.allSpecialties.join(', ') ?? '',
    );
    _isActive = doctor?.isActive ?? true;
  }

  ({String firstName, String lastName}) _splitName(String fullName) {
    final tokens = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return (firstName: '', lastName: '');
    if (tokens.length == 1) return (firstName: tokens.first, lastName: '');
    final last = tokens.removeLast();
    return (firstName: tokens.join(' '), lastName: last);
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _licenseController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _specialtiesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final specialties = _specialtiesController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final bool success;
    if (_isEditing) {
      final emailText = _emailController.text.trim();
      success = await widget.viewModel.updatePractitioner(
        practitionerId: widget.doctor!.id,
        email: emailText.isEmpty ? null : emailText,
        licenseNumber: _licenseController.text.trim(),
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        specialties: specialties,
        isActive: _isActive,
      );
    } else {
      success = await widget.viewModel.createPractitioner(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        licenseNumber: _licenseController.text.trim(),
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        specialties: specialties,
        isActive: _isActive,
      );
    }

    if (!mounted) return;
    if (success) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final isSaving =
            widget.viewModel.mutationStatus == LoadingStatus.loading;
        final error = widget.viewModel.mutationErrorMessage;

        return AlertDialog(
          title: Text(_isEditing ? 'Editar profesional' : 'Nuevo profesional'),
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
                      TextFormField(
                        controller: _firstNameController,
                        decoration: const InputDecoration(labelText: 'Nombre'),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Ingresa el nombre.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _lastNameController,
                        decoration: const InputDecoration(
                          labelText: 'Apellido',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Ingresa el apellido.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _licenseController,
                        decoration: const InputDecoration(
                          labelText: 'Matrícula',
                          hintText: 'Ej. MN 145892',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Ingresa la matrícula profesional.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: _isEditing
                              ? 'Correo electrónico (opcional)'
                              : 'Correo electrónico',
                        ),
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (_isEditing && trimmed.isEmpty) return null;
                          if (trimmed.isEmpty ||
                              !trimmed.contains('@') ||
                              !trimmed.contains('.')) {
                            return 'Ingresa un correo electrónico válido.';
                          }
                          return null;
                        },
                      ),
                      if (!_isEditing) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Contraseña inicial',
                            helperText: 'Mínimo 8 caracteres',
                          ),
                          validator: (value) =>
                              (value == null || value.length < 8)
                              ? 'La contraseña debe tener al menos 8 caracteres.'
                              : null,
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _specialtiesController,
                        decoration: const InputDecoration(
                          labelText: 'Especialidades (separadas por coma)',
                          hintText: 'Ej. Cardiología, Clínica Médica',
                        ),
                        validator: (value) {
                          final items = (value ?? '')
                              .split(',')
                              .map((e) => e.trim())
                              .where((e) => e.isNotEmpty)
                              .toList();
                          if (items.isEmpty) {
                            return 'Ingresa al menos una especialidad.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Profesional activo'),
                        value: _isActive,
                        onChanged: isSaving
                            ? null
                            : (value) => setState(() => _isActive = value),
                      ),
                      if (error != null &&
                          widget.viewModel.mutationStatus ==
                              LoadingStatus.error) ...[
                        const SizedBox(height: 8),
                        Text(
                          error,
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
              child: Text(
                isSaving
                    ? 'Guardando...'
                    : (_isEditing
                          ? 'Guardar cambios'
                          : 'Registrar profesional'),
              ),
            ),
          ],
        );
      },
    );
  }
}
