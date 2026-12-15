import 'package:clinica_vitalis_app/domain/models/patient.dart';
import 'package:clinica_vitalis_app/ui/core/utils/dni_validator.dart';
import 'package:clinica_vitalis_app/ui/patients/view_models/patient_registry_view_model.dart';
import 'package:clinica_vitalis_app/ui/patients/widgets/patient_registry_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('PatientRegistryModal', () {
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

    setUp(() async {
      mockPatientRepository = MockPatientRepository();
      when(() => mockPatientRepository.getPatients())
          .thenAnswer((_) async => testPatients);

      viewModel = PatientRegistryViewModel(
        patientRepository: mockPatientRepository,
      );
      await viewModel.load();
    });

    testWidgets(
      'renderiza cabecera, resumen KPI y tarjetas de pacientes del padrón con sus datos demográficos',
      (tester) async {
        await tester.pumpApp(PatientRegistryModal(viewModel: viewModel));

        expect(find.text('Padrón de Pacientes'), findsOneWidget);
        expect(find.text('Pacientes en Padrón'), findsOneWidget);
        expect(find.text('Resultados'), findsOneWidget);
        expect(find.text('Coberturas'), findsOneWidget);

        expect(find.text('María González'), findsOneWidget);
        expect(find.text('DNI: 38.492.102'), findsOneWidget);
        expect(find.text('Carlos Rodríguez'), findsOneWidget);
        expect(find.text('DNI: 32.104.589'), findsOneWidget);
      },
    );

    testWidgets(
      'filtra pacientes por buscador de texto y permite restablecer cuando no hay coincidencias',
      (tester) async {
        await tester.pumpApp(PatientRegistryModal(viewModel: viewModel));

        await tester.enterText(find.byType(TextField), '32104589');
        await tester.pumpAndSettle();

        expect(find.text('Carlos Rodríguez'), findsOneWidget);
        expect(find.text('María González'), findsNothing);

        await tester.enterText(find.byType(TextField), 'Inexistente 999');
        await tester.pumpAndSettle();

        expect(
          find.text('No se encontraron pacientes en el padrón'),
          findsOneWidget,
        );

        await tester.tap(find.text('Restablecer Búsqueda'));
        await tester.pumpAndSettle();

        expect(find.text('María González'), findsOneWidget);
        expect(find.text('Carlos Rodríguez'), findsOneWidget);
      },
    );

    testWidgets(
      'permite alternar al formulario de alta, validar campos y registrar un nuevo paciente en el padrón',
      (tester) async {
        const newPatient = Patient(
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
        ).thenAnswer((_) async => newPatient);

        await tester.pumpApp(PatientRegistryModal(viewModel: viewModel));

        await tester.tap(find.text('Nuevo Paciente'));
        await tester.pumpAndSettle();

        expect(
          find.text('Alta de Nuevo Paciente en el Padrón'),
          findsOneWidget,
        );

        // Verify validation with empty fields
        await tester.tap(find.text('Registrar Paciente'));
        await tester.pump();
        expect(find.text('Ingrese el nombre'), findsOneWidget);
        expect(find.text('Ingrese el apellido'), findsOneWidget);
        expect(find.text('Ingrese el DNI'), findsOneWidget);

        // Fill in form fields
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre'),
          'Lucía',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Apellido'),
          'Fernández',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'DNI'),
          '40.123.456',
        );
        await tester.enterText(
          find.widgetWithText(
            TextFormField,
            'Fecha de Nacimiento (DD/MM/AAAA)',
          ),
          '10/11/1997',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Teléfono de Contacto'),
          '+54 9 11 2233-4455',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Correo Electrónico'),
          'lucia.fernandez@email.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Domicilio'),
          'Av. Corrientes 800, CABA',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Obra Social / Plan'),
          'OSDE 210',
        );

        await tester.tap(find.text('Registrar Paciente'));
        await tester.pumpAndSettle();

        expect(
          find.text('Paciente registrado en el padrón correctamente'),
          findsOneWidget,
        );
        expect(find.text('Lucía Fernández'), findsOneWidget);
        expect(find.text('DNI: 40.123.456'), findsOneWidget);
      },
    );

    testWidgets('permite editar datos de un paciente desde el padrón', (
      tester,
    ) async {
      const updatedPatient = Patient(
        id: 'pac_124',
        name: 'Carlos Rodríguez Actualizado',
        dni: '32.104.589',
        birthDate: '22/09/1986',
        sex: 'Masculino',
        phone: '+54 9 11 0000-0000',
        email: 'carlos.actualizado@email.com',
        address: 'Nueva dirección',
        plan: 'Swiss Medical SMG20',
      );
      when(
        () => mockPatientRepository.updatePatient(
          patientId: 'pac_124',
          name: 'Carlos Rodríguez Actualizado',
          firstName: 'Carlos',
          lastName: 'Rodríguez Actualizado',
          dni: '32.104.589',
          birthDate: '22/09/1986',
          sex: 'Masculino',
          phone: '+54 9 11 0000-0000',
          email: 'carlos.actualizado@email.com',
          address: 'Nueva dirección',
          plan: 'Swiss Medical SMG20',
        ),
      ).thenAnswer((_) async => updatedPatient);

      await tester.pumpApp(PatientRegistryModal(viewModel: viewModel));
      await tester.tap(find.byTooltip('Editar paciente').last);
      await tester.pumpAndSettle();

      expect(find.text('Editar Paciente del Padrón'), findsOneWidget);
      expect(find.text('Guardar Cambios'), findsOneWidget);
      final firstNameField = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'Nombre'),
      );
      final lastNameField = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'Apellido'),
      );
      expect(firstNameField.controller!.text, 'Carlos');
      expect(lastNameField.controller!.text, 'Rodríguez');

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Apellido'),
        'Rodríguez Actualizado',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Teléfono de Contacto'),
        '+54 9 11 0000-0000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo Electrónico'),
        'carlos.actualizado@email.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Domicilio'),
        'Nueva dirección',
      );
      await tester.tap(find.text('Guardar Cambios'));
      await tester.pumpAndSettle();

      expect(find.text('Paciente actualizado correctamente'), findsOneWidget);
      expect(find.text('Carlos Rodríguez Actualizado'), findsOneWidget);
    });

    testWidgets(
      'valida en tiempo real el formato de DNI argentino (numérico, longitud 7-8) mientras el usuario escribe',
      (tester) async {
        await tester.pumpApp(
          PatientRegistryModal(
            viewModel: viewModel,
            initialShowRegistrationForm: true,
          ),
        );

        final dniField = find.widgetWithText(TextFormField, 'DNI');

        // Enter non-numeric characters -> real-time error without tapping button
        await tester.enterText(dniField, '3849A10');
        await tester.pump();

        expect(find.text(DniValidator.nonNumericErrorMessage), findsOneWidget);
        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
        expect(viewModel.isDniValid, isFalse);

        // Enter fewer than 7 digits -> real-time length error
        await tester.enterText(dniField, '123456');
        await tester.pump();

        expect(
          find.text(DniValidator.invalidLengthErrorMessage),
          findsOneWidget,
        );
        expect(viewModel.isDniValid, isFalse);

        // Enter more than 8 digits -> real-time length error
        await tester.enterText(dniField, '123456789');
        await tester.pump();

        expect(
          find.text(DniValidator.invalidLengthErrorMessage),
          findsOneWidget,
        );
        expect(viewModel.isDniValid, isFalse);

        // Enter valid 8-digit DNI -> error disappears and success icon is shown
        await tester.enterText(dniField, '38492102');
        await tester.pump();

        expect(find.text(DniValidator.nonNumericErrorMessage), findsNothing);
        expect(find.text(DniValidator.invalidLengthErrorMessage), findsNothing);
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(viewModel.isDniValid, isTrue);
      },
    );

    testWidgets(
      'E10: muestra error con Reintentar cuando falla la carga inicial y permite recuperar',
      (tester) async {
        when(() => mockPatientRepository.getPatients())
            .thenThrow(Exception('Error al cargar padrón'));

        final failingVm = PatientRegistryViewModel(
          patientRepository: mockPatientRepository,
        );
        await failingVm.load();

        await tester.pumpApp(PatientRegistryModal(viewModel: failingVm));

        expect(find.text('Reintentar'), findsOneWidget);

        when(() => mockPatientRepository.getPatients())
            .thenAnswer((_) async => testPatients);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('María González'), findsOneWidget);
      },
    );
  });
}
