import 'package:flutter/material.dart';

import 'health_staff_section_card.dart';

/// Form section for capturing SOAP clinical evolution notes.
class FormSoapWidget extends StatelessWidget {
  const FormSoapWidget({
    super.key,
    required this.subjectiveController,
    required this.objectiveController,
    required this.assessmentController,
    required this.planController,
  });

  final TextEditingController subjectiveController;
  final TextEditingController objectiveController;
  final TextEditingController assessmentController;
  final TextEditingController planController;

  @override
  Widget build(BuildContext context) => HealthStaffSectionCard(
    title: 'Evolución clínica · SOAP',
    icon: Icons.article_outlined,
    child: Column(
      children: [
        _SoapField(
          controller: subjectiveController,
          label: 'S · Subjetivo',
          hint: 'Síntomas y relato del paciente',
        ),
        const SizedBox(height: 12),
        _SoapField(
          controller: objectiveController,
          label: 'O · Objetivo',
          hint: 'Hallazgos del examen y signos',
        ),
        const SizedBox(height: 12),
        _SoapField(
          controller: assessmentController,
          label: 'A · Apreciación / Evaluación',
          hint: 'Impresión diagnóstica',
        ),
        const SizedBox(height: 12),
        _SoapField(
          controller: planController,
          label: 'P · Plan',
          hint: 'Conducta y seguimiento',
        ),
      ],
    ),
  );
}

class _SoapField extends StatelessWidget {
  const _SoapField({
    required this.controller,
    required this.label,
    required this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    minLines: 2,
    maxLines: 4,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      alignLabelWithHint: true,
    ),
    validator: (value) =>
        value == null || value.trim().isEmpty ? 'Completa esta sección.' : null,
  );
}
