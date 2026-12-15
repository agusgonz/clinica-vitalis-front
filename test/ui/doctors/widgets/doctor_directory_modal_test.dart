import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_directory_view_model.dart';
import 'package:clinica_vitalis_app/ui/doctors/widgets/doctor_directory_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('DoctorDirectoryModal', () {
    late MockAppointmentRepository mockRepository;
    late DoctorDirectoryViewModel viewModel;

    final testDoctors = [
      const Doctor(
        id: 'doc_1',
        name: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        branch: 'Sede Central',
        photoUrl: 'https://example.com/doc1.jpg',
        isActive: true,
        medicalLicense: 'MN 145892',
        specialties: ['Cardiología'],
      ),
      const Doctor(
        id: 'doc_2',
        name: 'Dra. Laura Paez',
        specialty: 'Medicina General',
        branch: 'Sede Norte',
        photoUrl: 'https://example.com/doc2.jpg',
        isActive: true,
        medicalLicense: 'MN 158902',
        specialties: ['Medicina General', 'Dermatología'],
      ),
      const Doctor(
        id: 'doc_3',
        name: 'Dr. Carlos Mendez',
        specialty: 'Pediatría',
        branch: 'Sede Sur',
        photoUrl: 'https://example.com/doc3.jpg',
        isActive: false,
        medicalLicense: 'MN 112233',
        specialties: ['Pediatría'],
      ),
    ];

    setUp(() async {
      mockRepository = MockAppointmentRepository();
      when(() => mockRepository.getSpecialties()).thenAnswer(
        (_) async => [
          'Cardiología',
          'Medicina General',
          'Dermatología',
          'Pediatría',
        ],
      );
      when(() => mockRepository.getAvailableDoctors())
          .thenAnswer((_) async => testDoctors);

      viewModel = DoctorDirectoryViewModel(repository: mockRepository);
      await viewModel.load();
    });

    testWidgets(
      'renderiza cabecera, métricas KPI y lista de profesionales con matrícula',
      (tester) async {
        await tester.pumpApp(DoctorDirectoryModal(viewModel: viewModel));

        expect(find.text('Cuerpo Médico y Especialidades'), findsOneWidget);
        expect(
          find.text('Panel Administrativo de Profesionales'),
          findsOneWidget,
        );
        expect(find.text('Profesionales'), findsOneWidget);
        expect(find.text('Habilitados'), findsOneWidget);
        expect(find.text('Especialidades'), findsOneWidget);

        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('MN 145892'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsOneWidget);
        expect(find.text('MN 158902'), findsOneWidget);
        expect(find.text('Dr. Carlos Mendez'), findsOneWidget);
        expect(find.text('MN 112233'), findsOneWidget);
        expect(find.text('Activo'), findsNWidgets(2));
        expect(find.text('Inactivo'), findsOneWidget);
      },
    );

    testWidgets('filtra profesionales por campo de búsqueda de texto', (
      tester,
    ) async {
      await tester.pumpApp(DoctorDirectoryModal(viewModel: viewModel));

      // Search by license number '158902'
      await tester.enterText(find.byType(TextField), '158902');
      await tester.pumpAndSettle();

      expect(find.text('Dra. Laura Paez'), findsOneWidget);
      expect(find.text('Dr. Roberto Gómez'), findsNothing);
      expect(find.text('Dr. Carlos Mendez'), findsNothing);
    });

    testWidgets(
      'muestra feedback visual cuando no hay coincidencias y botón restablece filtros',
      (tester) async {
        await tester.pumpApp(DoctorDirectoryModal(viewModel: viewModel));

        await tester.enterText(find.byType(TextField), 'Inexistente 999');
        await tester.pumpAndSettle();

        expect(find.text('No se encontraron profesionales'), findsOneWidget);
        expect(find.text('Restablecer Filtros'), findsOneWidget);

        await tester.tap(find.text('Restablecer Filtros'));
        await tester.pumpAndSettle();

        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsOneWidget);
        expect(find.text('Dr. Carlos Mendez'), findsOneWidget);
      },
    );

    testWidgets(
      'E10: muestra estado de error con Reintentar cuando falla la carga y recupera al reintentar',
      (tester) async {
        when(() => mockRepository.getAvailableDoctors())
            .thenThrow(Exception('Error de red'));

        final failingVm = DoctorDirectoryViewModel(repository: mockRepository);
        await failingVm.load();

        await tester.pumpApp(DoctorDirectoryModal(viewModel: failingVm));

        expect(find.text('Reintentar'), findsOneWidget);

        when(() => mockRepository.getAvailableDoctors())
            .thenAnswer((_) async => testDoctors);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
      },
    );

    testWidgets(
      'D07: valida alta de nuevo profesional (contraseña min 8) y registra POST /practitioners',
      (tester) async {
        const created = Doctor(
          id: 'doc_4',
          name: 'Dra. Sofía Vera',
          specialty: 'Neurología',
          branch: 'Sede Central',
          photoUrl: '',
          isActive: true,
          medicalLicense: 'MN 201122',
          specialties: ['Neurología'],
        );
        when(
          () => mockRepository.createPractitioner(
            email: 'sofia.vera@vitalis.com',
            password: 'password123',
            licenseNumber: 'MN 201122',
            firstName: 'Sofía',
            lastName: 'Vera',
            specialties: ['Neurología'],
            isActive: true,
          ),
        ).thenAnswer((_) async => created);

        await tester.pumpApp(DoctorDirectoryModal(viewModel: viewModel));

        await tester.tap(find.byKey(const Key('add_practitioner_button')));
        await tester.pumpAndSettle();

        expect(find.text('Nuevo profesional'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre'),
          'Sofía',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Apellido'),
          'Vera',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Matrícula'),
          'MN 201122',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Correo electrónico'),
          'sofia.vera@vitalis.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Contraseña inicial'),
          '123',
        );
        await tester.enterText(
          find.widgetWithText(
            TextFormField,
            'Especialidades (separadas por coma)',
          ),
          'Neurología',
        );

        await tester.tap(find.text('Registrar profesional'));
        await tester.pumpAndSettle();

        expect(
          find.text('La contraseña debe tener al menos 8 caracteres.'),
          findsOneWidget,
        );
        verifyNever(
          () => mockRepository.createPractitioner(
            email: any(named: 'email'),
            password: any(named: 'password'),
            licenseNumber: any(named: 'licenseNumber'),
            firstName: any(named: 'firstName'),
            lastName: any(named: 'lastName'),
            specialties: any(named: 'specialties'),
            isActive: any(named: 'isActive'),
          ),
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Contraseña inicial'),
          'password123',
        );
        await tester.tap(find.text('Registrar profesional'));
        await tester.pumpAndSettle();

        verify(
          () => mockRepository.createPractitioner(
            email: 'sofia.vera@vitalis.com',
            password: 'password123',
            licenseNumber: 'MN 201122',
            firstName: 'Sofía',
            lastName: 'Vera',
            specialties: ['Neurología'],
            isActive: true,
          ),
        ).called(1);
        expect(find.text('Dra. Sofía Vera'), findsOneWidget);
      },
    );

    testWidgets(
      'D07: permite editar profesional y cambiar su estado activo (PUT /practitioners/:id)',
      (tester) async {
        final updated = testDoctors.first.copyWith(
          isActive: false,
          medicalLicense: 'MN 145900',
        );
        when(
          () => mockRepository.updatePractitioner(
            practitionerId: 'doc_1',
            email: null,
            licenseNumber: 'MN 145900',
            firstName: 'Dr. Roberto',
            lastName: 'Gómez',
            specialties: ['Cardiología'],
            isActive: false,
          ),
        ).thenAnswer((_) async => updated);

        await tester.pumpApp(DoctorDirectoryModal(viewModel: viewModel));

        await tester.tap(find.byTooltip('Editar profesional').first);
        await tester.pumpAndSettle();

        expect(find.text('Editar profesional'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Matrícula'),
          'MN 145900',
        );
        await tester.tap(find.byType(Switch));
        await tester.pump();

        await tester.tap(find.text('Guardar cambios'));
        await tester.pumpAndSettle();

        verify(
          () => mockRepository.updatePractitioner(
            practitionerId: 'doc_1',
            email: null,
            licenseNumber: 'MN 145900',
            firstName: 'Dr. Roberto',
            lastName: 'Gómez',
            specialties: ['Cardiología'],
            isActive: false,
          ),
        ).called(1);
        expect(find.text('MN 145900'), findsOneWidget);
      },
    );
  });
}
