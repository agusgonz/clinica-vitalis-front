import 'package:clinica_vitalis_app/domain/models/clinical_encounter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClinicalEncounter and Forms', () {
    test('FormVitals formatea correctamente sus valores', () {
      const vitals = FormVitals(
        systolicPressure: 120,
        diastolicPressure: 80,
        weight: 70.5,
        temperature: 36.6,
      );

      expect(vitals.systolicPressure, equals(120));
      expect(vitals.diastolicPressure, equals(80));
      expect(vitals.weight, equals(70.5));
      expect(vitals.temperature, equals(36.6));
      expect(vitals.bloodPressureFormatted, equals('120/80 mmHg'));
      expect(vitals.weightFormatted, equals('70.5 kg'));
      expect(vitals.temperatureFormatted, equals('36.6 °C'));
    });

    test('ClinicalEncounter almacena correctamente todos sus campos', () {
      final now = DateTime(2026, 8, 20, 10, 30);
      const vitals = FormVitals(
        systolicPressure: 130,
        diastolicPressure: 85,
        weight: 75.0,
        temperature: 36.8,
      );
      const soap = FormSoap(
        subjective: 'Paciente refiere cefalea leve ocasional.',
        objective: 'Normotenso con medicación habitual.',
        assessment: 'Hipertensión arterial controlada.',
        plan: 'Continuar con Enalapril 10mg diario. Control en 6 meses.',
      );

      final encounter = ClinicalEncounter(
        id: 'enc_001',
        doctorName: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        reason: 'Control rutinario de hipertensión',
        date: now,
        vitals: vitals,
        soap: soap,
        appointmentId: 'turno_100',
      );

      expect(encounter.id, equals('enc_001'));
      expect(encounter.doctorName, equals('Dr. Roberto Gómez'));
      expect(encounter.specialty, equals('Cardiología'));
      expect(encounter.reason, equals('Control rutinario de hipertensión'));
      expect(encounter.date, equals(now));
      expect(encounter.vitals, equals(vitals));
      expect(encounter.soap, equals(soap));
      expect(encounter.appointmentId, equals('turno_100'));
    });

    test(
      'FormVitals.validate valida rangos Swagger y systolicBP > diastolicBP',
      () {
        expect(
          const FormVitals(
            systolicPressure: 40,
            diastolicPressure: 20,
            weight: 0.5,
            temperature: 30,
          ).validate(),
          isNull,
        );
        expect(
          const FormVitals(
            systolicPressure: 300,
            diastolicPressure: 200,
            weight: 500,
            temperature: 45,
          ).validate(),
          isNull,
        );
        expect(
          const FormVitals(
            systolicPressure: 39,
            diastolicPressure: 20,
            weight: 70,
            temperature: 36.5,
          ).validate(),
          isNotNull,
        );
        expect(
          const FormVitals(
            systolicPressure: 120,
            diastolicPressure: 120,
            weight: 70,
            temperature: 36.5,
          ).validate(),
          equals('La presión sistólica debe ser mayor que la diastólica.'),
        );
        expect(
          const FormVitals(
            systolicPressure: 80,
            diastolicPressure: 100,
            weight: 70,
            temperature: 36.5,
          ).validate(),
          equals('La presión sistólica debe ser mayor que la diastólica.'),
        );
      },
    );
  });
}
