import 'package:flutter/material.dart';

import '../../../domain/models/clinical_encounter.dart';
import 'health_staff_section_card.dart';

/// Form section for recording patient vital signs.
class FormVitalsWidget extends StatelessWidget {
  const FormVitalsWidget({
    super.key,
    required this.systolicController,
    required this.diastolicController,
    required this.weightController,
    required this.temperatureController,
  });

  final TextEditingController systolicController;
  final TextEditingController diastolicController;
  final TextEditingController weightController;
  final TextEditingController temperatureController;

  @override
  Widget build(BuildContext context) => HealthStaffSectionCard(
    title: 'Signos vitales',
    icon: Icons.monitor_heart_outlined,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680
            ? 4
            : constraints.maxWidth >= 440
            ? 2
            : 1;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _NumericField(
              width: width,
              controller: systolicController,
              label: 'Presión sistólica (mmHg)',
              integerOnly: true,
              min: FormVitals.minSystolicBP,
              max: FormVitals.maxSystolicBP,
              extraValidator: (systolic) {
                final diastolic = int.tryParse(diastolicController.text.trim());
                if (diastolic != null && systolic <= diastolic) {
                  return 'Debe ser mayor que la presión diastólica.';
                }
                return null;
              },
            ),
            _NumericField(
              width: width,
              controller: diastolicController,
              label: 'Presión diastólica (mmHg)',
              integerOnly: true,
              min: FormVitals.minDiastolicBP,
              max: FormVitals.maxDiastolicBP,
              extraValidator: (diastolic) {
                final systolic = int.tryParse(systolicController.text.trim());
                if (systolic != null && systolic <= diastolic) {
                  return 'Debe ser menor que la presión sistólica.';
                }
                return null;
              },
            ),
            _NumericField(
              width: width,
              controller: weightController,
              label: 'Peso (kg)',
              min: FormVitals.minWeight,
              max: FormVitals.maxWeight,
            ),
            _NumericField(
              width: width,
              controller: temperatureController,
              label: 'Temperatura (°C)',
              min: FormVitals.minTemperature,
              max: FormVitals.maxTemperature,
            ),
          ],
        );
      },
    ),
  );
}

class _NumericField extends StatelessWidget {
  const _NumericField({
    required this.width,
    required this.controller,
    required this.label,
    required this.min,
    required this.max,
    this.integerOnly = false,
    this.extraValidator,
  });

  final double width;
  final TextEditingController controller;
  final String label;
  final num min;
  final num max;
  final bool integerOnly;
  final String? Function(num value)? extraValidator;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        final parsed = integerOnly
            ? int.tryParse(value ?? '')
            : double.tryParse((value ?? '').replaceAll(',', '.'));
        if (parsed == null) return 'Ingresa un valor válido.';
        if (parsed < min || parsed > max) {
          return 'El valor debe estar entre $min y $max.';
        }
        return extraValidator?.call(parsed);
      },
    ),
  );
}
