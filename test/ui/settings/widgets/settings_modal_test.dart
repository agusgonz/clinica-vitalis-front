import 'package:clinica_vitalis_app/ui/settings/view_models/settings_view_model.dart';
import 'package:clinica_vitalis_app/ui/settings/widgets/settings_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('SettingsModal', () {
    late MockPatientRepository mockPatientRepository;
    late SettingsViewModel viewModel;

    setUp(() async {
      mockPatientRepository = MockPatientRepository();
      when(() => mockPatientRepository.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockPatientRepository.clearCache()).thenReturn(null);

      viewModel = SettingsViewModel(patientRepository: mockPatientRepository);
      await viewModel.load();
    });

    testWidgets(
      'renderiza tarjeta de perfil con nombre, DNI, teléfono, correo, plan y opciones de ajustes',
      (tester) async {
        await tester.pumpApp(SettingsModal(viewModel: viewModel));

        expect(find.byType(PatientProfileCard), findsOneWidget);
        expect(find.text('Configuración de Cuenta'), findsOneWidget);
        expect(find.text('María González'), findsOneWidget);
        expect(find.text('38.492.102'), findsOneWidget);
        expect(find.text('+54 9 11 4567-8901'), findsOneWidget);
        expect(find.text('maria.gonzalez@email.com'), findsOneWidget);
        expect(find.text('Plan OSDE 310'), findsOneWidget);
        expect(find.text('Paciente Verificado'), findsOneWidget);
        expect(find.text('DNI'), findsOneWidget);
        expect(find.text('Teléfono'), findsOneWidget);
        expect(find.text('Editar Datos Personales'), findsOneWidget);
        expect(find.text('Notificaciones y Alertas'), findsOneWidget);
        expect(find.text('Cambiar Contraseña'), findsNothing);
        expect(find.text('Cerrar Sesión'), findsOneWidget);
      },
    );

    testWidgets(
      'actualiza reactivamente la tarjeta de perfil cuando cambian los datos en el ViewModel',
      (tester) async {
        final updatedPatient = TestFixtures.patient.copyWith(
          name: 'María E. González',
          dni: '38.492.999',
          phone: '+54 9 11 9999-0000',
          email: 'maria.actualizada@email.com',
        );

        when(
          () => mockPatientRepository.updateProfile(
            name: 'María E. González',
            dni: '38.492.999',
            phone: '+54 9 11 9999-0000',
            email: 'maria.actualizada@email.com',
          ),
        ).thenAnswer((_) async => updatedPatient);

        await tester.pumpApp(SettingsModal(viewModel: viewModel));

        await viewModel.updateProfile(
          name: 'María E. González',
          dni: '38.492.999',
          phone: '+54 9 11 9999-0000',
          email: 'maria.actualizada@email.com',
        );
        await tester.pump();

        expect(find.text('María E. González'), findsOneWidget);
        expect(find.text('38.492.999'), findsOneWidget);
        expect(find.text('+54 9 11 9999-0000'), findsOneWidget);
        expect(find.text('maria.actualizada@email.com'), findsOneWidget);
      },
    );

    testWidgets(
      'E12: Editar Datos Personales abre diálogo conectado a updateProfile y Notificaciones solicita permiso',
      (tester) async {
        final updatedPatient = TestFixtures.patient.copyWith(
          name: 'María Editada',
        );
        when(
          () => mockPatientRepository.updateProfile(
            name: 'María Editada',
            phone: any(named: 'phone'),
            email: any(named: 'email'),
            address: any(named: 'address'),
          ),
        ).thenAnswer((_) async => updatedPatient);

        await tester.pumpApp(SettingsModal(viewModel: viewModel));

        await tester.tap(find.text('Editar Datos Personales'));
        await tester.pumpAndSettle();

        expect(find.text('Guardar'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre y Apellido'),
          'María Editada',
        );
        await tester.tap(find.text('Guardar'));
        await tester.pumpAndSettle();

        expect(find.text('Datos personales actualizados.'), findsOneWidget);
        expect(find.text('María Editada'), findsOneWidget);

        ScaffoldMessenger.of(tester.element(find.byType(SettingsModal)))
            .clearSnackBars();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Notificaciones y Alertas'));
        await tester.pumpAndSettle();
        expect(
          find.text('Permisos de notificación concedidos con éxito.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'muestra toast de advertencia cuando se deniegan los permisos de notificación (degradación elegante)',
      (tester) async {
        final mockNotificationRepo = MockNotificationRepository();
        when(() => mockNotificationRepo.requestNotificationPermission())
            .thenAnswer((_) async => false);

        final vmWithNotif = SettingsViewModel(
          patientRepository: mockPatientRepository,
          notificationRepository: mockNotificationRepo,
        );
        await vmWithNotif.load();

        await tester.pumpApp(SettingsModal(viewModel: vmWithNotif));

        await tester.tap(find.text('Notificaciones y Alertas'));
        await tester.pump();

        expect(
          find.text(
            'Permisos denegados. Los avisos y turnos estarán disponibles dentro de la app.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ejecuta logout en el ViewModel, cierra el modal y muestra toast de advertencia al tocar Cerrar Sesión',
      (tester) async {
        await tester.pumpApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => SettingsModal(viewModel: viewModel),
              ),
              child: const Text('Abrir Ajustes'),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Ajustes'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Cerrar Sesión'));
        await tester.pumpAndSettle();

        expect(find.text('Configuración de Cuenta'), findsNothing);
        expect(
          find.text('Sesión cerrada correctamente. Redirigiendo...'),
          findsOneWidget,
        );
        verify(() => mockPatientRepository.clearCache()).called(1);
      },
    );
  });
}
