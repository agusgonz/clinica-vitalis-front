import 'package:clinica_vitalis_app/data/repositories/patient_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';
import '../../helpers/platform_fakes.dart';

void main() {
  group('PatientRepository', () {
    late MockPatientService mockService;
    late PatientRepository repository;

    final rawProfile = <String, dynamic>{
      'id': 'pac_123',
      'name': 'María González',
      'dni': '38.492.102',
      'birth_date': '15/04/1994',
      'sex': 'Femenino',
      'phone': '+54 9 11 4567-8901',
      'email': 'maria.gonzalez@email.com',
      'address': 'Av. Santa Fe 1234, CABA',
      'plan': 'Plan OSDE 310',
      'photo_url': 'https://example.com/patient.jpg',
      'metrics': [
        {'label': 'Presión', 'value': '120/80', 'status': 'Normal'},
        {'label': 'Sangre', 'value': 'A +', 'status': 'Verificado'},
      ],
    };

    final rawSecondPatient = <String, dynamic>{
      'id': 'pac_124',
      'name': 'Carlos Rodríguez',
      'dni': '32.104.589',
      'birth_date': '22/09/1986',
      'sex': 'Masculino',
      'phone': '+54 9 11 5544-3322',
      'email': 'carlos.rodriguez@email.com',
      'address': 'Av. Cabildo 2040, CABA',
      'plan': 'Swiss Medical SMG20',
      'photo_url': 'https://example.com/patient2.jpg',
      'metrics': <Map<String, dynamic>>[],
    };

    setUp(() {
      mockService = MockPatientService();
      repository = PatientRepository(service: mockService);
    });

    test('mapea correctamente el mapa crudo del servicio a un modelo Patient con todos sus datos demográficos', () async {
      when(() => mockService.getProfile()).thenAnswer((_) async => rawProfile);

      final patient = await repository.getProfile();

      expect(patient.id, equals('pac_123'));
      expect(patient.name, equals('María González'));
      expect(patient.dni, equals('38.492.102'));
      expect(patient.birthDate, equals('15/04/1994'));
      expect(patient.sex, equals('Femenino'));
      expect(patient.phone, equals('+54 9 11 4567-8901'));
      expect(patient.email, equals('maria.gonzalez@email.com'));
      expect(patient.address, equals('Av. Santa Fe 1234, CABA'));
      expect(patient.plan, equals('Plan OSDE 310'));
      expect(patient.photoUrl, equals('https://example.com/patient.jpg'));
      expect(patient.metrics, hasLength(2));
      expect(patient.metrics[0].label, equals('Presión'));
      expect(patient.metrics[0].value, equals('120/80'));
      expect(patient.metrics[0].status, equals('Normal'));
      expect(patient.metrics[1].label, equals('Sangre'));
      expect(patient.metrics[1].status, equals('Verificado'));

      verify(() => mockService.getProfile()).called(1);
    });

    test('retorna el paciente en caché en llamadas subsecuentes sin volver a invocar el servicio', () async {
      when(() => mockService.getProfile()).thenAnswer((_) async => rawProfile);

      final firstCall = await repository.getProfile();
      final secondCall = await repository.getProfile();

      expect(identical(firstCall, secondCall), isTrue);
      verify(() => mockService.getProfile()).called(1);
    });

    test('forceRefresh en getProfile omite la caché e invoca nuevamente al servicio', () async {
      when(() => mockService.getProfile()).thenAnswer((_) async => rawProfile);

      await repository.getProfile();
      await repository.getProfile(forceRefresh: true);

      verify(() => mockService.getProfile()).called(2);
    });

    test(
      'usa la copia en caché al solicitar refresh sin conectividad',
      () async {
        when(() => mockService.getProfile())
            .thenAnswer((_) async => rawProfile);
        final offlineRepository = PatientRepository(
          service: mockService,
          capabilities: FakeCapabilities(
            connectivityChanges: const Stream<bool>.empty(),
            currentConnectivity: false,
          ),
        );

        final initialProfile = await offlineRepository.getProfile();
        final refreshedProfile = await offlineRepository.getProfile(
          forceRefresh: true,
        );

        expect(identical(refreshedProfile, initialProfile), isTrue);
        verify(() => mockService.getProfile()).called(1);
      },
    );

    test('propaga la excepción si el servicio falla', () async {
      when(() => mockService.getProfile()).thenThrow(Exception('Error de red'));

      expect(() => repository.getProfile(), throwsException);
    });

    test('updateProfile envía los cambios al servicio, actualiza la caché del perfil y sincroniza el padrón en memoria', () async {
      final updatedRaw = <String, dynamic>{
        ...rawProfile,
        'phone': '+54 9 11 9999-0000',
        'email': 'maria.nueva@email.com',
      };

      when(() => mockService.getPatients())
          .thenAnswer((_) async => [rawProfile, rawSecondPatient]);
      when(
        () => mockService.updateProfile(profileData: any(named: 'profileData')),
      ).thenAnswer((_) async => updatedRaw);

      // Preload patient registry into cache
      await repository.getPatients();

      final updated = await repository.updateProfile(
        phone: '+54 9 11 9999-0000',
        email: 'maria.nueva@email.com',
      );

      expect(updated.phone, equals('+54 9 11 9999-0000'));
      expect(updated.email, equals('maria.nueva@email.com'));

      verify(
        () => mockService.updateProfile(
          profileData: {
            'phone': '+54 9 11 9999-0000',
            'email': 'maria.nueva@email.com',
          },
        ),
      ).called(1);

      // Verify getProfile returns the new patient from cache without calling getProfile()
      final cachedProfile = await repository.getProfile();
      expect(identical(cachedProfile, updated), isTrue);
      verifyNever(() => mockService.getProfile());

      // Verify the cached patient registry was also updated
      final cachedPatients = await repository.getPatients();
      expect(cachedPatients.first.phone, equals('+54 9 11 9999-0000'));
      verify(() => mockService.getPatients()).called(1);
    });

    test('updatePatient actualiza el padrón en caché conservando la identidad del paciente', () async {
      final rawUpdatedPatient = <String, dynamic>{
        ...rawSecondPatient,
        'name': 'Carlos Rodríguez Actualizado',
        'phone': '+54 9 11 0000-0000',
      };
      when(() => mockService.getPatients())
          .thenAnswer((_) async => [rawProfile, rawSecondPatient]);
      when(
        () => mockService.updatePatient(
          patientId: 'pac_124',
          patientData: any(named: 'patientData'),
        ),
      ).thenAnswer((_) async => rawUpdatedPatient);

      await repository.getPatients();
      final updated = await repository.updatePatient(
        patientId: 'pac_124',
        name: 'Carlos Rodríguez Actualizado',
        dni: '32.104.589',
        birthDate: '22/09/1986',
        sex: 'Masculino',
        phone: '+54 9 11 0000-0000',
        email: 'carlos.rodriguez@email.com',
        address: 'Av. Cabildo 2040, CABA',
        plan: 'Swiss Medical SMG20',
      );

      expect(updated.id, 'pac_124');
      expect(updated.name, 'Carlos Rodríguez Actualizado');
      final patients = await repository.getPatients();
      expect(patients, hasLength(2));
      expect(patients.last, updated);
      verify(
        () => mockService.updatePatient(
          patientId: 'pac_124',
          patientData: any(named: 'patientData'),
        ),
      ).called(1);
    });

    test('getPatients mapea la lista del padrón, la guarda en caché y retorna una lista inmutable', () async {
      when(() => mockService.getPatients())
          .thenAnswer((_) async => [rawProfile, rawSecondPatient]);

      final firstList = await repository.getPatients();
      final secondList = await repository.getPatients();

      expect(firstList, hasLength(2));
      expect(firstList[0].name, equals('María González'));
      expect(firstList[1].name, equals('Carlos Rodríguez'));
      expect(secondList, equals(firstList));
      expect(() => firstList.clear(), throwsUnsupportedError);

      verify(() => mockService.getPatients()).called(1);
    });

    test('registerPatient crea un nuevo paciente en el servicio y lo agrega a la caché del padrón si existe', () async {
      final rawNewPatient = <String, dynamic>{
        'id': 'pac_125',
        'name': 'Lucía Fernández',
        'dni': '40.123.456',
        'birth_date': '10/11/1997',
        'sex': 'Femenino',
        'phone': '+54 9 11 2233-4455',
        'email': 'lucia.fernandez@email.com',
        'address': 'Av. Corrientes 800, CABA',
        'plan': 'OSDE 210',
        'photo_url': '',
        'metrics': <Map<String, dynamic>>[],
      };

      when(() => mockService.getPatients())
          .thenAnswer((_) async => [rawProfile]);
      when(
        () => mockService.createPatient(patientData: any(named: 'patientData')),
      ).thenAnswer((_) async => rawNewPatient);

      await repository.getPatients();

      final created = await repository.registerPatient(
        name: 'Lucía Fernández',
        dni: '40.123.456',
        birthDate: '10/11/1997',
        sex: 'Femenino',
        phone: '+54 9 11 2233-4455',
        email: 'lucia.fernandez@email.com',
        address: 'Av. Corrientes 800, CABA',
        plan: 'OSDE 210',
      );

      expect(created.id, equals('pac_125'));
      expect(created.name, equals('Lucía Fernández'));
      expect(created.dni, equals('40.123.456'));

      final updatedPadron = await repository.getPatients();
      expect(updatedPadron, hasLength(2));
      expect(updatedPadron.last.id, equals('pac_125'));
      verify(() => mockService.getPatients()).called(1);
    });

    test('clearCache purga la caché en memoria obligando a consultar el servicio nuevamente', () async {
      when(() => mockService.getProfile()).thenAnswer((_) async => rawProfile);

      await repository.getProfile();
      repository.clearCache();
      await repository.getProfile();

      verify(() => mockService.getProfile()).called(2);
    });

    test('maps Spanish backend patient payload with missing plan and photoUrl safely', () async {
      when(() => mockService.getProfile()).thenAnswer(
        (_) async => {
          '_id': '65b0c79f12ab34cd56ef7890',
          'dni': '12345678',
          'nombre': 'Carlos',
          'apellido': 'Santoro',
          'fechaNacimiento': '1985-04-20T00:00:00.000Z',
          'sexo': 'M',
          'telefono': '2614445566',
          'email': 'carlos@vitalis.com',
          'direccion': 'Av. San Martín 1234, Mendoza',
        },
      );

      final patient = await repository.getProfile();

      expect(patient.id, equals('65b0c79f12ab34cd56ef7890'));
      expect(patient.name, equals('Carlos Santoro'));
      expect(patient.dni, equals('12345678'));
      expect(patient.birthDate, equals('20/04/1985'));
      expect(patient.sex, equals('Masculino'));
      expect(patient.phone, equals('2614445566'));
      expect(patient.email, equals('carlos@vitalis.com'));
      expect(patient.address, equals('Av. San Martín 1234, Mendoza'));
      expect(patient.plan, isEmpty);
      expect(patient.photoUrl, isEmpty);
      expect(patient.metrics, isEmpty);
    });

    test(
      'maps English backend patient payload with OTHER gender cleanly',
      () async {
        when(() => mockService.getProfile()).thenAnswer(
          (_) async => {
            '_id': '65b0c79f12ab34cd56ef7891',
            'dni': '22334455',
            'firstName': 'Alex',
            'lastName': 'Rivera',
            'birthDate': '1992-09-10T00:00:00.000Z',
            'gender': 'OTHER',
            'phone': '2615550000',
            'email': 'alex@vitalis.com',
            'address': 'Calle Belgrano 500, Mendoza',
          },
        );

        final patient = await repository.getProfile();

        expect(patient.id, equals('65b0c79f12ab34cd56ef7891'));
        expect(patient.name, equals('Alex Rivera'));
        expect(patient.dni, equals('22334455'));
        expect(patient.birthDate, equals('10/09/1992'));
        expect(patient.sex, equals('Otro'));
        expect(patient.phone, equals('2615550000'));
        expect(patient.email, equals('alex@vitalis.com'));
        expect(patient.address, equals('Calle Belgrano 500, Mendoza'));
      },
    );

    test(
      'getProfile sirve desde la caché en memoria cuando falla el servicio',
      () async {
        when(() => mockService.getProfile())
            .thenAnswer((_) async => rawProfile);

        await repository.getProfile();

        when(() => mockService.getProfile())
            .thenThrow(Exception('Error de red'));

        final profile = await repository.getProfile(forceRefresh: true);
        expect(profile.id, equals('pac_123'));
        expect(profile.name, equals('María González'));
      },
    );

    test(
      'getPatients sirve desde la caché en memoria cuando falla el servicio',
      () async {
        when(() => mockService.getPatients())
            .thenAnswer((_) async => [rawProfile, rawSecondPatient]);

        await repository.getPatients();

        when(() => mockService.getPatients())
            .thenThrow(Exception('Error de red'));

        final patients = await repository.getPatients(forceRefresh: true);
        expect(patients, hasLength(2));
        expect(patients[0].id, equals('pac_123'));
      },
    );

    test('getPatientById consulta al servicio y mapea el paciente', () async {
      when(() => mockService.getPatientById(patientId: 'pac_124'))
          .thenAnswer((_) async => rawSecondPatient);

      final patient = await repository.getPatientById('pac_124');

      expect(patient.id, equals('pac_124'));
      expect(patient.name, equals('Carlos Rodríguez'));
      verify(() => mockService.getPatientById(patientId: 'pac_124')).called(1);
    });

    test(
      'registerPatient reenvía firstName y lastName explícitos al servicio',
      () async {
        when(
          () => mockService.createPatient(
            patientData: any(named: 'patientData'),
          ),
        ).thenAnswer(
          (_) async => {
            '_id': 'pac_new_9',
            'firstName': 'María Laura',
            'lastName': 'De Luca',
            'dni': '38492102',
            'birthDate': '1994-04-15',
            'gender': 'F',
          },
        );

        final created = await repository.registerPatient(
          firstName: 'María Laura',
          lastName: 'De Luca',
          dni: '38492102',
          birthDate: '15/04/1994',
          sex: 'Femenino',
          phone: '2614000000',
          email: 'ml@vitalis.com',
        );

        expect(created.name, equals('María Laura De Luca'));
        verify(
          () => mockService.createPatient(
            patientData: {
              'name': 'María Laura De Luca',
              'firstName': 'María Laura',
              'lastName': 'De Luca',
              'dni': '38492102',
              'birth_date': '15/04/1994',
              'sex': 'Femenino',
              'phone': '2614000000',
              'email': 'ml@vitalis.com',
              'address': '',
              'plan': 'Particular',
            },
          ),
        ).called(1);
      },
    );
  });
}
