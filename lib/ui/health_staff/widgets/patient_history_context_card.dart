import 'package:flutter/material.dart';

import '../../../domain/models/clinical_encounter.dart';
import '../../core/theme/app_colors.dart';
import '../view_models/clinical_encounter_view_model.dart';
import 'health_staff_section_card.dart';

/// Displays the patient's active problems, previous encounters, and documents.
class PatientHistoryContextCard extends StatelessWidget {
  const PatientHistoryContextCard({super.key, required this.viewModel});

  final ClinicalEncounterViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final encounters = _resolvedEncounters();
    final activeProblems = viewModel.problems
        .where((problem) => problem.isActive)
        .toList(growable: false);

    return HealthStaffSectionCard(
      title: 'Antecedentes clínicos',
      icon: Icons.history_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activeProblems.isNotEmpty) ...[
            const Text(
              'Problemas activos',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.slate700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: activeProblems
                  .map(
                    (problem) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.amber50,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.amber200),
                      ),
                      child: Text(
                        '${problem.title} · ${problem.category.label}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.slate800,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],
          if (encounters.isEmpty)
            const Text(
              'No hay encuentros previos disponibles.',
              style: TextStyle(color: AppColors.slate500),
            )
          else ...[
            Text(
              'Últimas consultas (${encounters.length})',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.slate700,
              ),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < encounters.length && i < 4; i++)
              _EncounterHistoryTile(
                encounter: encounters[i],
                initiallyExpanded: i == 0,
              ),
          ],
          if (viewModel.documents.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Documentos previos: ${viewModel.documents.map((document) => document.title).join(' · ')}',
              style: const TextStyle(fontSize: 12, color: AppColors.slate600),
            ),
          ],
        ],
      ),
    );
  }

  List<ClinicalEncounter> _resolvedEncounters() {
    final result = <ClinicalEncounter>[...viewModel.savedEncounters];
    final latest = viewModel.latestEncounter;
    if (latest != null && !result.any((item) => item.id == latest.id)) {
      result.insert(0, latest);
    }
    return result;
  }
}

class _EncounterHistoryTile extends StatelessWidget {
  const _EncounterHistoryTile({
    required this.encounter,
    required this.initiallyExpanded,
  });

  final ClinicalEncounter encounter;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final localDate = encounter.date.toLocal();
    final dateStr =
        '${localDate.day.toString().padLeft(2, '0')}/'
        '${localDate.month.toString().padLeft(2, '0')}/'
        '${localDate.year}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate200),
      ),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          encounter.reason.isEmpty ? 'Consulta clínica' : encounter.reason,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.slate800,
          ),
        ),
        subtitle: Text(
          '$dateStr · ${encounter.doctorName} · ${encounter.specialty}',
          style: const TextStyle(fontSize: 11, color: AppColors.slate500),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Signos: ${encounter.vitals.bloodPressureFormatted} · '
                  '${encounter.vitals.weightFormatted} · '
                  '${encounter.vitals.temperatureFormatted}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slate700,
                  ),
                ),
                if (encounter.soap.assessment.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Evaluación previa: ${encounter.soap.assessment}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate700,
                    ),
                  ),
                ],
                if (encounter.soap.plan.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Plan previo: ${encounter.soap.plan}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
