import 'package:flutter/material.dart';

import '../../../domain/models/medical_problem.dart';
import '../../core/theme/app_colors.dart';

class MedicalProblemsCard extends StatelessWidget {
  const MedicalProblemsCard({
    super.key,
    required this.problems,
    this.onViewAll,
  });

  final List<MedicalProblem> problems;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PROBLEMAS MÉDICOS Y ANTECEDENTES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.slate800,
                  letterSpacing: 0.6,
                ),
              ),
              if (problems.isNotEmpty && onViewAll != null)
                GestureDetector(
                  onTap: onViewAll,
                  child: const Text(
                    'Ver Todo',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.skybrand600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (problems.isEmpty)
            const _EmptyProblemsView()
          else
            ...problems
                .take(3)
                .map(
                  (problem) => Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: _MedicalProblemItem(problem: problem),
                  ),
                ),
        ],
      ),
    );
  }
}

class _EmptyProblemsView extends StatelessWidget {
  const _EmptyProblemsView();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            color: AppColors.emerald600,
            size: 24,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sin problemas médicos registrados',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.slate700,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'No posees diagnósticos activos ni antecedentes cargados.',
                  style: TextStyle(fontSize: 10, color: AppColors.slate500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicalProblemItem extends StatelessWidget {
  const _MedicalProblemItem({required this.problem});

  final MedicalProblem problem;

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$day/$month/$year';
  }

  @override
  Widget build(BuildContext context) {
    Color tagBg;
    Color tagColor;
    switch (problem.category) {
      case MedicalProblemCategory.acute:
        tagBg = AppColors.rose50;
        tagColor = AppColors.rose600;
        break;
      case MedicalProblemCategory.chronic:
        tagBg = AppColors.skybrand50;
        tagColor = AppColors.skybrand700;
        break;
      case MedicalProblemCategory.history:
        tagBg = AppColors.slate100;
        tagColor = AppColors.slate600;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate100),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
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
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        problem.title,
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
                        'Desde ${_formatDate(problem.diagnosisDate)} • ${problem.isActive ? 'Activo' : 'Inactivo'}',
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
    );
  }
}
