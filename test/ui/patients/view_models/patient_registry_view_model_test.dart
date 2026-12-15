import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/domain/models/patient.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/core/utils/birth_date_validator.dart';
import 'package:clinica_vitalis_app/ui/core/utils/dni_validator.dart';
import 'package:clinica_vitalis_app/ui/patients/view_models/patient_registry_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('PatientRegistryViewModel', () {
    late MockPatientRepository mockPatientRepository;
    late PatientRegistryViewModel viewModel;

    const secondPatient = Patient(
      id: 'pac_124',
      name: 'Carlos Rodríguez',
      dni: '32.104.589',
      birthDate: '22/09/1986',
      sex: 'Masculino',
      phone: '+54 9 11 5544-3322',
      email: 'carlos.rodriguez@email.com',
      address: 'Av. Cabildo 2040, CABA',
      plan: 'Swiss Medical SMG20',
    );

    final testPatients = <Patient>[TestFixtures.patient, secondPatient];

    setUp(() {
      mockPatientRepository = MockPatientRepository();
      when(() => mockPatientRepository.getPatients())
          .thenAnswer((_) async => testPatients);

      viewModel = PatientRegistryViewModel(
        patientRepository: mockPatientRepository,
      );
    });

    test('inicia con estado initial y colecciones vacías', () {
      expect(viewModel.status, equals(LoadingStatus.initial));
      expect(viewModel.patients, isEmpty);
      expect(viewModel.filteredPatients, isEmpty);
      expect(viewModel.availablePlans, isEmpty);
      expect(viewModel.searchQuery, isEmpty);
      expect(viewModel.selectedPlanFilter, isNull);
      expect(viewModel.isRegistering, isFalse);
      expect(viewModel.errorMessage, isNull);
    });

    test(
      'load() obtiene los pacientes del padrón y calcula planes disponibles',
      () async {
        await viewModel.load();

        expect(viewModel.status, equals(LoadingStatus.success));
        expect(viewModel.totalPatientsCount, equals(2));
        expect(viewModel.patients, hasLength(2));
        expect(
          viewModel.availablePlans,
          equals(['Plan OSDE 310', 'Swiss Medical SMG20']),
        );
      },
    );

    test(
      'load() cambia a estado error si el repositorio lanza excepción',
      () async {
        when(() => mockPatientRepository.getPatients())
            .thenThrow(Exception('Error de red'));

        await viewModel.load();

        expect(viewModel.status, equals(LoadingStatus.error));
        expect(viewModel.errorMessage, isNotNull);
      },
    );

    test(
      'filtra pacientes por nombre, DNI (con o sin puntos), correo y teléfono',
      () async {
        await viewModel.load();

        // By name
        viewModel.setSearchQuery('Carlos');
        expect(viewModel.filteredPatients, hasLength(1));
        expect(
          viewModel.filteredPatients.first.name,
          equals('Carlos Rodríguez'),
        );

        // By DNI without dots
        viewModel.setSearchQuery('38492102');
        expect(viewModel.filteredPatients, hasLength(1));
        expect(viewModel.filteredPatients.first.name, equals('María González'));

        // By email
        viewModel.setSearchQuery('carlos.rodriguez@');
        expect(viewModel.filteredPatients, hasLength(1));
        expect(viewModel.filteredPatients.first.id, equals('pac_124'));
      },
    );

    test(
      'filtra pacientes por plan médico y restablece con clearFilters()',
      () async {
        await viewModel.load();

        viewModel.filterByPlan('Swiss Medical SMG20');
        expect(viewModel.filteredPatients, hasLength(1));
        expect(
          viewModel.filteredPatients.first.name,
          equals('Carlos Rodríguez'),
        );

        viewModel.filterByPlan('Todos');
        expect(viewModel.selectedPlanFilter, isNull);
        expect(viewModel.filteredPatients, hasLength(2));

        viewModel.setSearchQuery('Inexistente');
        viewModel.filterByPlan('Plan OSDE 310');
        expect(viewModel.filteredPatients, isEmpty);

        viewModel.clearFilters();
        expect(viewModel.searchQuery, isEmpty);
        expect(viewModel.selectedPlanFilter, isNull);
        expect(viewModel.filteredPatients, hasLength(2));
      },
    );

    test('registerPatient() da de alta un nuevo paciente y lo agrega al listado reactivo', () async {
      const createdPatient = Patient(
        id: 'pac_125',
        name: 'Lucía Fernández',
        dni: '40.123.456',
        birthDate: '10/11/1997',
        sex: 'Femenino',
        phone: '+54 9 11 2233-4455',
        email: 'lucia.fernandez@email.com',
        address: 'Av. Corrientes 800, CABA',
        plan: 'OSDE 210',
      );

      when(
        () => mockPatientRepository.registerPatient(
          name: 'Lucía Fernández',
          firstName: 'Lucía',
          lastName: 'Fernández',
          dni: '40.123.456',
          birthDate: '10/11/1997',
          sex: 'Femenino',
          phone: '+54 9 11 2233-4455',
          email: 'lucia.fernandez@email.com',
          address: 'Av. Corrientes 800, CABA',
          plan: 'OSDE 210',
        ),
      ).thenAnswer((_) async => createdPatient);

      await viewModel.load();

      final ok = await viewModel.registerPatient(
        firstName: 'Lucía',
        lastName: 'Fernández',
        dni: '40.123.456',
        birthDate: '10/11/1997',
        sex: 'Femenino',
        phone: '+54 9 11 2233-4455',
        email: 'lucia.fernandez@email.com',
        address: 'Av. Corrientes 800, CABA',
        plan: 'OSDE 210',
      );

      expect(ok, isTrue);
      expect(viewModel.totalPatientsCount, equals(3));
      expect(viewModel.patients.last, equals(createdPatient));
    });

    test('validateDniInRealTime() valida en tiempo real formato de DNI argentino (numérico, longitud 7-8)', () {
      expect(viewModel.dniDraft, isEmpty);
      expect(viewModel.dniValidationError, isNull);
      expect(viewModel.isDniValid, isFalse);

      // Invalid alphanumeric DNI
      final nonNumericError = viewModel.validateDniInRealTime('3849A102');
      expect(nonNumericError, equals(DniValidator.nonNumericErrorMessage));
      expect(
        viewModel.dniValidationError,
        equals(DniValidator.nonNumericErrorMessage),
      );
      expect(viewModel.isDniValid, isFalse);

      // Short DNI (< 7 digits)
      final shortError = viewModel.validateDniInRealTime('123456');
      expect(shortError, equals(DniValidator.invalidLengthErrorMessage));
      expect(viewModel.isDniValid, isFalse);

      // Long DNI (> 8 digits)
      final longError = viewModel.validateDniInRealTime('123456789');
      expect(longError, equals(DniValidator.invalidLengthErrorMessage));
      expect(viewModel.isDniValid, isFalse);

      // Valid 7-digit Argentine DNI
      expect(viewModel.validateDniInRealTime('1234567'), isNull);
      expect(viewModel.dniValidationError, isNull);
      expect(viewModel.isDniValid, isTrue);

      // Valid 8-digit Argentine DNI with dots
      expect(viewModel.validateDniInRealTime('38.492.102'), isNull);
      expect(viewModel.dniValidationError, isNull);
      expect(viewModel.isDniValid, isTrue);

      viewModel.resetDniValidation();
      expect(viewModel.dniDraft, isEmpty);
      expect(viewModel.dniValidationError, isNull);
      expect(viewModel.isDniValid, isFalse);
    });

    test(
      'updatePatient() valida el DNI y reemplaza el registro en la lista',
      () async {
        await viewModel.load();
        const updatedPatient = Patient(
          id: 'pac_124',
          name: 'Carlos Rodríguez Editado',
          dni: '32.104.589',
          birthDate: '22/09/1986',
          sex: 'Masculino',
          phone: '+54 9 11 0000-0000',
          email: 'carlos.nuevo@email.com',
          address: 'Nueva dirección',
          plan: 'Swiss Medical SMG20',
        );
        when(
          () => mockPatientRepository.updatePatient(
            patientId: 'pac_124',
            name: 'Carlos Rodríguez Editado',
            firstName: 'Carlos',
            lastName: 'Rodríguez Editado',
            dni: '32.104.589',
            birthDate: '22/09/1986',
            sex: 'Masculino',
            phone: '+54 9 11 0000-0000',
            email: 'carlos.nuevo@email.com',
            address: 'Nueva dirección',
            plan: 'Swiss Medical SMG20',
          ),
        ).thenAnswer((_) async => updatedPatient);

        final success = await viewModel.updatePatient(
          patientId: 'pac_124',
          firstName: 'Carlos',
          lastName: 'Rodríguez Editado',
          dni: updatedPatient.dni,
          birthDate: updatedPatient.birthDate,
          sex: updatedPatient.sex,
          phone: updatedPatient.phone,
          email: updatedPatient.email,
          address: updatedPatient.address,
          plan: updatedPatient.plan,
        );

        expect(success, isTrue);
        expect(viewModel.totalPatientsCount, 2);
        expect(viewModel.patients.last, updatedPatient);
        verify(
          () => mockPatientRepository.updatePatient(
            patientId: 'pac_124',
            name: 'Carlos Rodríguez Editado',
            firstName: 'Carlos',
            lastName: 'Rodríguez Editado',
            dni: updatedPatient.dni,
            birthDate: updatedPatient.birthDate,
            sex: updatedPatient.sex,
            phone: updatedPatient.phone,
            email: updatedPatient.email,
            address: updatedPatient.address,
            plan: updatedPatient.plan,
          ),
        ).called(1);
      },
    );

    test('registerPatient() bloquea el alta si el DNI no cumple el formato argentino', () async {
      final ok = await viewModel.registerPatient(
        firstName: 'Paciente',
        lastName: 'Inválido',
        dni: '12345',
        birthDate: '10/11/1997',
        sex: 'Femenino',
        phone: '+54 9 11 2233-4455',
        email: 'invalido@email.com',
      );

      expect(ok, isFalse);
      expect(
        viewModel.errorMessage,
        equals(DniValidator.invalidLengthErrorMessage),
      );
      expect(
        viewModel.dniValidationError,
        equals(DniValidator.invalidLengthErrorMessage),
      );
      verifyNever(
        () => mockPatientRepository.registerPatient(
          name: any(named: 'name'),
          firstName: any(named: 'firstName'),
          lastName: any(named: 'lastName'),
          dni: any(named: 'dni'),
          birthDate: any(named: 'birthDate'),
          sex: any(named: 'sex'),
          phone: any(named: 'phone'),
          email: any(named: 'email'),
          address: any(named: 'address'),
          plan: any(named: 'plan'),
        ),
      );
    });

    test(
      'registerPatient() bloquea el alta si falta apellido o tiene menos de 2 caracteres',
      () async {
        final ok = await viewModel.registerPatient(
          name: 'Agus',
          dni: '38492102',
          birthDate: '10/05/2004',
          sex: 'Masculino',
          phone: '265847958',
          email: 'agus@gmail.com',
        );

        expect(ok, isFalse);
        expect(
          viewModel.errorMessage,
          equals(
            'El apellido es obligatorio y debe tener al menos 2 caracteres.',
          ),
        );
        verifyNever(
          () => mockPatientRepository.registerPatient(
            name: any(named: 'name'),
            firstName: any(named: 'firstName'),
            lastName: any(named: 'lastName'),
            dni: any(named: 'dni'),
            birthDate: any(named: 'birthDate'),
            sex: any(named: 'sex'),
            phone: any(named: 'phone'),
            email: any(named: 'email'),
            address: any(named: 'address'),
            plan: any(named: 'plan'),
          ),
        );
      },
    );

    test(
      'registerPatient() bloquea el alta si la fecha de nacimiento es inválida',
      () async {
        final ok = await viewModel.registerPatient(
          firstName: 'Agus',
          lastName: 'Pérez',
          dni: '38492102',
          birthDate: '31/02/2004',
          sex: 'Masculino',
          phone: '265847958',
          email: 'agus@gmail.com',
        );

        expect(ok, isFalse);
        expect(
          viewModel.errorMessage,
          equals(BirthDateValidator.invalidDateErrorMessage),
        );
      },
    );

    test(
      'registerPatient() propaga mensajes de error 400 del backend en errorMessage',
      () async {
        when(
          () => mockPatientRepository.registerPatient(
            name: any(named: 'name'),
            firstName: any(named: 'firstName'),
            lastName: any(named: 'lastName'),
            dni: any(named: 'dni'),
            birthDate: any(named: 'birthDate'),
            sex: any(named: 'sex'),
            phone: any(named: 'phone'),
            email: any(named: 'email'),
            address: any(named: 'address'),
            plan: any(named: 'plan'),
          ),
        ).thenThrow(
          const BadRequestException(
            message: 'Validation failed',
            errors: [
              {'message': 'Last name is required'},
            ],
          ),
        );

        final ok = await viewModel.registerPatient(
          firstName: 'Agus',
          lastName: 'Pérez',
          dni: '38492102',
          birthDate: '10/05/2004',
          sex: 'Masculino',
          phone: '265847958',
          email: 'agus@gmail.com',
        );

        expect(ok, isFalse);
        expect(viewModel.errorMessage, equals('Last name is required'));
      },
    );
  });
}
