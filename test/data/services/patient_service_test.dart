import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/services/patient_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PatientService', () {
    late PatientService service;

    setUp(() {
      service = const PatientService();
    });

    test('implementa el contrato IPatientService', () {
      expect(service, isA<IPatientService>());
    });

    test('getProfile retorna la estructura demográfica completa del paciente y sus métricas', () async {
      final profile = await service.getProfile();

      expect(profile['id'], equals('pac_123'));
      expect(profile['name'], equals('María González'));
      expect(profile['dni'], equals('38.492.102'));
      expect(profile['birth_date'], equals('15/04/1994'));
      expect(profile['sex'], equals('Femenino'));
      expect(profile['phone'], equals('+54 9 11 4567-8901'));
      expect(profile['email'], equals('maria.gonzalez@email.com'));
      expect(profile['address'], equals('Av. Santa Fe 1234, CABA'));
      expect(profile['plan'], equals('Plan OSDE 310'));
      expect(profile['photo_url'], isA<String>());
      expect((profile['photo_url'] as String), isNotEmpty);

      final metrics = profile['metrics'] as List<dynamic>;
      expect(metrics, hasLength(3));
      expect(
        metrics[0],
        equals({'label': 'Presión', 'value': '120/80', 'status': 'Normal'}),
      );
      expect(
        metrics[1],
        equals({'label': 'Sangre', 'value': 'A +', 'status': 'Verificado'}),
      );
      expect(
        metrics[2],
        equals({'label': 'Ritmo Card.', 'value': '72 BPM', 'status': 'Óptimo'}),
      );
    });

    test('updateProfile retorna los datos actualizados combinados y mantiene el servicio stateless', () async {
      final updated = await service.updateProfile(
        profileData: {
          'phone': '+54 9 11 9999-8888',
          'email': 'maria.actualizada@email.com',
          'address': 'Av. Libertador 1500, CABA',
        },
      );

      expect(updated['id'], equals('pac_123'));
      expect(updated['name'], equals('María González'));
      expect(updated['dni'], equals('38.492.102'));
      expect(updated['phone'], equals('+54 9 11 9999-8888'));
      expect(updated['email'], equals('maria.actualizada@email.com'));
      expect(updated['address'], equals('Av. Libertador 1500, CABA'));

      // Verify the service is stateless and does not retain mutated state between calls
      final freshProfile = await service.getProfile();
      expect(freshProfile['phone'], equals('+54 9 11 4567-8901'));
      expect(freshProfile['email'], equals('maria.gonzalez@email.com'));
    });

    test(
      'getPatients retorna la lista de pacientes registrados en el padrón',
      () async {
        final patients = await service.getPatients();

        expect(patients, hasLength(2));
        expect(patients.first['id'], equals('pac_123'));
        expect(patients.first['name'], equals('María González'));
        expect(patients.last['id'], equals('pac_124'));
        expect(patients.last['name'], equals('Carlos Rodríguez'));
        expect(patients.last['dni'], equals('32.104.589'));
      },
    );

    test('createPatient retorna el mapa crudo del nuevo paciente con id autogenerado y valores por defecto', () async {
      final created = await service.createPatient(
        patientData: {
          'name': 'Lucía Fernández',
          'dni': '40.123.456',
          'birth_date': '10/11/1997',
          'sex': 'Femenino',
          'phone': '+54 9 11 2233-4455',
          'email': 'lucia.fernandez@email.com',
        },
      );

      expect(created['id'], isA<String>());
      expect((created['id'] as String).startsWith('pac_'), isTrue);
      expect(created['name'], equals('Lucía Fernández'));
      expect(created['dni'], equals('40.123.456'));
      expect(created['birth_date'], equals('10/11/1997'));
      expect(created['sex'], equals('Femenino'));
      expect(created['phone'], equals('+54 9 11 2233-4455'));
      expect(created['email'], equals('lucia.fernandez@email.com'));
      expect(created['plan'], equals('Particular'));
      expect(created['metrics'], isEmpty);
    });

    test(
      'getPatientById retorna el paciente mock o lanza NotFoundException',
      () async {
        final patient = await service.getPatientById(patientId: 'pac_124');
        expect(patient['id'], equals('pac_124'));
        expect(patient['name'], equals('Carlos Rodríguez'));

        await expectLater(
          () => service.getPatientById(patientId: 'missing_id'),
          throwsA(isA<NotFoundException>()),
        );
      },
    );
  });
}
