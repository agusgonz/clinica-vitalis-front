import 'package:flutter/material.dart';

import '../../../domain/models/clinical_encounter.dart';
import '../../core/theme/app_colors.dart';

class LatestEncounterCard extends StatelessWidget {
  const LatestEncounterCard({super.key, required this.encounter, this.onTap});

  final ClinicalEncounter? encounter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.slate200),
      ),
      child: encounter == null
          ? const _EmptyEncounterView()
          : _EncounterContentView(encounter: encounter!),
    );

    if (onTap == null || encounter == null) {
      return content;
    }

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: content,
      ),
    );
  }
}

class _EmptyEncounterView extends StatelessWidget {
  const _EmptyEncounterView();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ÚLTIMA CONSULTA Y FORMULARIOS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.slate800,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.assignment_outlined,
                color: AppColors.slate400,
                size: 28,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sin consultas previas registradas',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate700,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Los signos vitales y evoluciones médicas se cargarán al asistir a una consulta.',
                      style: TextStyle(fontSize: 10, color: AppColors.slate500),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EncounterContentView extends StatelessWidget {
  const _EncounterContentView({required this.encounter});

  final ClinicalEncounter encounter;

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$day/$month/$year';
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (encounter.specialty.trim().isNotEmpty) encounter.specialty.trim(),
      if (encounter.reason.trim().isNotEmpty) encounter.reason.trim(),
    ].join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Flexible(
              child: Text(
                'ÚLTIMA CONSULTA Y FORMULARIOS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.slate800,
                  letterSpacing: 0.6,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.skybrand50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.skybrand200),
              ),
              child: Text(
                _formatDate(encounter.date),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.skybrand700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.skybrand100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.medical_services_outlined,
                color: AppColors.skybrand700,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    encounter.doctorName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.slate800,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'SIGNOS VITALES',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: AppColors.slate400,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        if (encounter.hasVitals)
          Row(
            children: [
              _VitalMetricItem(
                icon: Icons.favorite_border_rounded,
                label: 'Presión Arterial',
                value: encounter.vitals.bloodPressureFormatted,
                color: AppColors.rose600,
                backgroundColor: AppColors.rose50,
              ),
              const SizedBox(width: 8),
              _VitalMetricItem(
                icon: Icons.monitor_weight_outlined,
                label: 'Peso',
                value: encounter.vitals.weightFormatted,
                color: AppColors.skybrand700,
                backgroundColor: AppColors.skybrand50,
              ),
              const SizedBox(width: 8),
              _VitalMetricItem(
                icon: Icons.thermostat_outlined,
                label: 'Temperatura',
                value: encounter.vitals.temperatureFormatted,
                color: AppColors.emerald600,
                backgroundColor: AppColors.emerald50,
              ),
            ],
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.slate50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.slate100),
            ),
            child: const Text(
              'Signos vitales aún no registrados en esta consulta.',
              style: TextStyle(fontSize: 11, color: AppColors.slate500),
            ),
          ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.slate100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    size: 16,
                    color: AppColors.skybrand600,
                  ),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Evolución e Indicaciones',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (!encounter.hasSoap)
                const Text(
                  'Evolución clínica pendiente de registro.',
                  style: TextStyle(fontSize: 11, color: AppColors.slate500),
                )
              else ...[
                if (encounter.soap.assessment.trim().isNotEmpty)
                  Text(
                    'Diagnóstico: ${encounter.soap.assessment}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate800,
                    ),
                  ),
                if (encounter.soap.plan.trim().isNotEmpty) ...[
                  if (encounter.soap.assessment.trim().isNotEmpty)
                    const SizedBox(height: 4),
                  Text(
                    'Plan: ${encounter.soap.plan}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.slate600,
                    ),
                  ),
                ],
                if (encounter.soap.assessment.trim().isEmpty &&
                    encounter.soap.plan.trim().isEmpty)
                  Text(
                    encounter.soap.subjective.trim().isNotEmpty
                        ? encounter.soap.subjective
                        : encounter.soap.objective,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.slate700,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _VitalMetricItem extends StatelessWidget {
  const _VitalMetricItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.backgroundColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withAlpha(50)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 8, color: AppColors.slate500),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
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
