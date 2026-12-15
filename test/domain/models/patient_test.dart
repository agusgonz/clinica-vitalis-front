import 'package:clinica_vitalis_app/domain/models/patient.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HealthMetric', () {
    test('debe almacenar label, value y status correctamente', () {
      const metric = HealthMetric(
        label: 'Presión',
        value: '120/80',
        status: 'Normal',
      );

      expect(metric.label, equals('Presión'));
      expect(metric.value, equals('120/80'));
      expect(metric.status, equals('Normal'));
    });

    test(
      'copyWith debe crear una copia modificando solo los campos especificados',
      () {
        const metric = HealthMetric(
          label: 'Presión',
          value: '120/80',
          status: 'Normal',
        );

        final updated = metric.copyWith(value: '130/85', status: 'Atención');

        expect(updated.label, equals('Presión'));
        expect(updated.value, equals('130/85'));
        expect(updated.status, equals('Atención'));
        expect(metric.copyWith(), equals(metric));
      },
    );

    test('debe comparar por valor con == y generar hashCode consistente', () {
      const metric1 = HealthMetric(
        label: 'Presión',
        value: '120/80',
        status: 'Normal',
      );
      const metric2 = HealthMetric(
        label: 'Presión',
        value: '120/80',
        status: 'Normal',
      );
      const metric3 = HealthMetric(
        label: 'Sangre',
        value: 'A +',
        status: 'Verificado',
      );

      expect(metric1, equals(metric2));
      expect(metric1.hashCode, equals(metric2.hashCode));
      expect(metric1, isNot(equals(metric3)));
    });
  });

  group('Patient', () {
    test('debe almacenar todos los datos demográficos, de contacto y métricas del paciente', () {
      const metrics = [
        HealthMetric(label: 'Presión', value: '120/80', status: 'Normal'),
        HealthMetric(label: 'Sangre', value: 'A +', status: 'Verificado'),
      ];

      const patient = Patient(
        id: 'pac_123',
        name: 'María González',
        dni: '38.492.102',
        birthDate: '15/04/1994',
        sex: 'Femenino',
        phone: '+54 9 11 4567-8901',
        email: 'maria.gonzalez@email.com',
        address: 'Av. Santa Fe 1234, CABA',
        plan: 'Plan OSDE 310',
        photoUrl: 'https://example.com/avatar.jpg',
        metrics: metrics,
      );

      expect(patient.id, equals('pac_123'));
      expect(patient.name, equals('María González'));
      expect(patient.dni, equals('38.492.102'));
      expect(patient.birthDate, equals('15/04/1994'));
      expect(patient.sex, equals('Femenino'));
      expect(patient.phone, equals('+54 9 11 4567-8901'));
      expect(patient.email, equals('maria.gonzalez@email.com'));
      expect(patient.address, equals('Av. Santa Fe 1234, CABA'));
      expect(patient.plan, equals('Plan OSDE 310'));
      expect(patient.photoUrl, equals('https://example.com/avatar.jpg'));
      expect(patient.metrics, hasLength(2));
      expect(patient.metrics.first.label, equals('Presión'));
      expect(patient.metrics.last.value, equals('A +'));
    });

    test('debe asignar valores por defecto vacíos a campos opcionales y métricas vacías', () {
      const patient = Patient(
        id: 'pac_000',
        name: 'Juan Pérez',
        dni: '11.222.333',
      );

      expect(patient.birthDate, isEmpty);
      expect(patient.sex, isEmpty);
      expect(patient.phone, isEmpty);
      expect(patient.email, isEmpty);
      expect(patient.address, isEmpty);
      expect(patient.plan, isEmpty);
      expect(patient.photoUrl, isEmpty);
      expect(patient.metrics, isEmpty);
    });

    test('copyWith debe crear una nueva instancia inmutable con los campos actualizados', () {
      const original = Patient(
        id: 'pac_123',
        name: 'María González',
        dni: '38.492.102',
        birthDate: '15/04/1994',
        sex: 'Femenino',
        phone: '+54 9 11 4567-8901',
        email: 'maria.gonzalez@email.com',
        address: 'Av. Santa Fe 1234, CABA',
        plan: 'Plan OSDE 310',
        photoUrl: 'https://example.com/avatar.jpg',
      );

      final updated = original.copyWith(
        phone: '+54 9 11 9999-0000',
        email: 'maria.nueva@email.com',
        address: 'Av. Libertador 500, CABA',
      );

      expect(updated.id, equals(original.id));
      expect(updated.name, equals(original.name));
      expect(updated.dni, equals(original.dni));
      expect(updated.birthDate, equals(original.birthDate));
      expect(updated.sex, equals(original.sex));
      expect(updated.phone, equals('+54 9 11 9999-0000'));
      expect(updated.email, equals('maria.nueva@email.com'));
      expect(updated.address, equals('Av. Libertador 500, CABA'));
      expect(updated.plan, equals(original.plan));
      expect(original.copyWith(), equals(original));
    });

    test('debe comparar por valor con == y generar hashCode consistente', () {
      const patient1 = Patient(
        id: 'pac_123',
        name: 'María González',
        dni: '38.492.102',
        birthDate: '15/04/1994',
        sex: 'Femenino',
        phone: '+54 9 11 4567-8901',
        email: 'maria.gonzalez@email.com',
        metrics: [
          HealthMetric(label: 'Presión', value: '120/80', status: 'Normal'),
        ],
      );
      const patient2 = Patient(
        id: 'pac_123',
        name: 'María González',
        dni: '38.492.102',
        birthDate: '15/04/1994',
        sex: 'Femenino',
        phone: '+54 9 11 4567-8901',
        email: 'maria.gonzalez@email.com',
        metrics: [
          HealthMetric(label: 'Presión', value: '120/80', status: 'Normal'),
        ],
      );
      const patientDifferent = Patient(
        id: 'pac_999',
        name: 'Otro Paciente',
        dni: '22.333.444',
      );

      expect(patient1, equals(patient2));
      expect(patient1.hashCode, equals(patient2.hashCode));
      expect(patient1, isNot(equals(patientDifferent)));
    });
  });
}
