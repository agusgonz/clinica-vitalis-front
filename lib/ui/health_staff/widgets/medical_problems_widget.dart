import 'package:flutter/material.dart';

import '../../../domain/models/medical_problem.dart';
import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../view_models/clinical_encounter_view_model.dart';
import 'health_staff_section_card.dart';

/// Displays existing medical problems and allows queuing diagnoses for the
/// current encounter (or linking directly when an encounter was already saved).
class MedicalProblemsWidget extends StatefulWidget {
  const MedicalProblemsWidget({
    super.key,
    required this.viewModel,
    required this.patientId,
  });

  final ClinicalEncounterViewModel viewModel;
  final String patientId;

  @override
  State<MedicalProblemsWidget> createState() => _MedicalProblemsWidgetState();
}

class _MedicalProblemsWidgetState extends State<MedicalProblemsWidget> {
  final _titleController = TextEditingController();
  MedicalProblemCategory _category = MedicalProblemCategory.acute;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pending = widget.viewModel.pendingProblems;
    final existing = widget.viewModel.problems;

    return HealthStaffSectionCard(
      title: 'Diagnósticos y problemas médicos',
      icon: Icons.medical_information_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (existing.isEmpty)
            const Text(
              'No hay problemas previos registrados.',
              style: TextStyle(color: AppColors.slate500, fontSize: 13),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: existing
                  .map(
                    (problem) => Chip(
                      avatar: Icon(
                        problem.isActive
                            ? Icons.favorite_outline
                            : Icons.history,
                        size: 16,
                        color: problem.isActive
                            ? AppColors.skybrand700
                            : AppColors.slate500,
                      ),
                      label: Text(
                        '${problem.title} · ${problem.category.label}',
                      ),
                    ),
                  )
                  .toList(),
            ),
          if (pending.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'A vincular en este encuentro:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.skybrand700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < pending.length; i++)
                  InputChip(
                    key: Key('pending_problem_chip_$i'),
                    backgroundColor: AppColors.skybrand50,
                    side: const BorderSide(color: AppColors.skybrand200),
                    avatar: const Icon(
                      Icons.add_task_rounded,
                      size: 16,
                      color: AppColors.skybrand700,
                    ),
                    label: Text(
                      '${pending[i].title} · ${pending[i].category.label}',
                      style: const TextStyle(
                        color: AppColors.slate800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    deleteButtonTooltipMessage: 'Quitar diagnóstico',
                    onDeleted: () => widget.viewModel.removePendingProblemAt(i),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 640;
              final titleField = TextField(
                key: const Key('medical_problem_title_field'),
                controller: _titleController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addProblem(),
                decoration: const InputDecoration(
                  labelText: 'Nuevo diagnóstico o problema',
                  hintText: 'Ej. Hipertensión arterial, Cefalea tensional',
                ),
              );
              final categoryDropdown =
                  DropdownButtonFormField<MedicalProblemCategory>(
                    key: const Key('medical_problem_category_field'),
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: MedicalProblemCategory.values
                        .map(
                          (category) => DropdownMenuItem(
                            value: category,
                            child: Text(category.label),
                          ),
                        )
                        .toList(),
                    onChanged: (category) {
                      if (category != null) {
                        setState(() => _category = category);
                      }
                    },
                  );
              final addButton = FilledButton.tonalIcon(
                key: const Key('add_medical_problem_button'),
                onPressed: widget.viewModel.status == LoadingStatus.loading
                    ? null
                    : _addProblem,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Agregar al encuentro'),
              );

              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleField,
                    const SizedBox(height: 10),
                    categoryDropdown,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerRight, child: addButton),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: titleField),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: categoryDropdown),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: addButton,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          const Text(
            'Los diagnósticos agregados se vincularán automáticamente al registrar el encuentro.',
            style: TextStyle(fontSize: 12, color: AppColors.slate500),
          ),
        ],
      ),
    );
  }

  void _addProblem() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ToastHelper.showWarning(
        context,
        'Ingresa el nombre del diagnóstico antes de agregar.',
      );
      return;
    }
    widget.viewModel.addPendingProblem(title: title, category: _category);
    _titleController.clear();
  }
}
