import 'package:clinica_vitalis_app/domain/models/time_slot.dart';
import 'package:clinica_vitalis_app/ui/appointments/view_models/appointment_view_model.dart';
import 'package:clinica_vitalis_app/ui/appointments/widgets/appointment_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(FakeDoctor());
  });

  group('AppointmentModal', () {
    late MockAppointmentRepository mockRepository;
    late AppointmentViewModel viewModel;

    setUp(() async {
      mockRepository = MockAppointmentRepository();
      when(() => mockRepository.getSpecialties()).thenAnswer(
        (_) async => [
          'Cardiología',
          'Dermatología',
          'Medicina General',
          'Pediatría',
        ],
      );
      when(
        () => mockRepository.getAvailableDoctors(),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(
        () => mockRepository.getAvailableSlots(
          doctorId: any(named: 'doctorId'),
          date: any(named: 'date'),
        ),
      ).thenAnswer(
        (_) async => const [
          TimeSlot(startTime: '08:30', endTime: '09:00', isAvailable: true),
          TimeSlot(startTime: '09:00', endTime: '09:30', isAvailable: true),
          TimeSlot(startTime: '09:30', endTime: '10:00', isAvailable: true),
          TimeSlot(startTime: '10:30', endTime: '11:00', isAvailable: true),
          TimeSlot(startTime: '11:30', endTime: '12:00', isAvailable: false),
          TimeSlot(startTime: '14:00', endTime: '14:30', isAvailable: true),
          TimeSlot(startTime: '15:00', endTime: '15:30', isAvailable: true),
          TimeSlot(startTime: '16:00', endTime: '16:30', isAvailable: true),
        ],
      );

      viewModel = AppointmentViewModel(
        repository: mockRepository,
        initialDate: DateTime(2026, 8, 21),
      );
      await viewModel.load();
    });

    testWidgets(
      'renderiza secciones de especialidad, médicos y horarios disponibles con matrículas',
      (tester) async {
        await tester.pumpApp(AppointmentModal(viewModel: viewModel));

        expect(find.text('Solicitar Nuevo Turno'), findsOneWidget);
        expect(find.text('1. SELECCIONA ESPECIALIDAD'), findsOneWidget);
        expect(find.text('2. SELECCIONA PROFESIONAL'), findsOneWidget);
        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsOneWidget);
        expect(find.text('MN 145892'), findsOneWidget);
        expect(find.text('MN 158902'), findsOneWidget);

        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(find.text('3. FECHA Y HORA DISPONIBLES'), findsOneWidget);
        expect(find.text('09:00 HS'), findsOneWidget);
        expect(find.text('10:30 HS'), findsOneWidget);
        expect(find.text('15:00 HS'), findsOneWidget);
      },
    );

    testWidgets(
      'permite seleccionar especialidad mediante chips interactivos',
      (tester) async {
        await tester.pumpApp(AppointmentModal(viewModel: viewModel));

        // Select 'Cardiología' chip
        final chipFinder = find.widgetWithText(ChoiceChip, 'Cardiología');
        expect(chipFinder, findsOneWidget);
        await tester.tap(chipFinder);
        await tester.pumpAndSettle();

        expect(viewModel.selectedSpecialty, equals('Cardiología'));
        expect(viewModel.filteredDoctors, equals([TestFixtures.doctor1]));
        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsNothing);

        // Tap 'Todas' chip to reset
        final allChipFinder = find.widgetWithText(ChoiceChip, 'Todas');
        await tester.tap(allChipFinder);
        await tester.pumpAndSettle();

        expect(viewModel.selectedSpecialty, isNull);
        expect(viewModel.filteredDoctors, hasLength(2));
        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsOneWidget);
      },
    );

    testWidgets(
      'muestra feedback visual cuando no hay médicos disponibles para una especialidad',
      (tester) async {
        await tester.pumpApp(AppointmentModal(viewModel: viewModel));

        // Select 'Pediatría' (neither of the 2 doctors has Pediatría)
        final pediatriaChip = find.widgetWithText(ChoiceChip, 'Pediatría');
        await tester.tap(pediatriaChip);
        await tester.pumpAndSettle();

        expect(find.text('No hay profesionales disponibles'), findsOneWidget);
        expect(find.textContaining('Pediatría'), findsWidgets);
        expect(find.text('Ver todos los profesionales'), findsOneWidget);

        // Tap reset filter button
        await tester.tap(find.text('Ver todos los profesionales'));
        await tester.pumpAndSettle();

        expect(viewModel.selectedSpecialty, isNull);
        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsOneWidget);
      },
    );

    testWidgets(
      'permite cambiar la fecha mediante el calendario horizontal y muestra turnos agrupados',
      (tester) async {
        await tester.pumpApp(AppointmentModal(viewModel: viewModel));

        await tester.drag(find.byType(ListView), const Offset(0, -150));
        await tester.pumpAndSettle();

        // Tap day 22 in the horizontal calendar
        final day22 = find.text('22');
        expect(day22, findsOneWidget);
        await tester.tap(day22);
        await tester.pumpAndSettle();

        expect(viewModel.selectedDate.day, equals(22));
        expect(viewModel.formattedSelectedDate, equals('22 / 08 / 2026'));

        // Scroll to view available time slots
        await tester.drag(find.byType(ListView), const Offset(0, -250));
        await tester.pumpAndSettle();
        expect(find.text('Turnos Mañana (08:00 - 13:00)'), findsOneWidget);

        await tester.drag(find.byType(ListView), const Offset(0, -150));
        await tester.pumpAndSettle();
        expect(find.text('Turnos Tarde (13:00 - 19:00)'), findsOneWidget);
      },
    );

    testWidgets(
      'permite seleccionar especialidad en dropdown, médico, horario y confirmar el turno',
      (tester) async {
        when(
          () => mockRepository.bookAppointment(
            doctor: any(named: 'doctor'),
            dateTime: any(named: 'dateTime'),
            patientId: any(named: 'patientId'),
            reason: any(named: 'reason'),
          ),
        ).thenAnswer((_) async => TestFixtures.upcomingAppointment);

        await tester.pumpApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => AppointmentModal(viewModel: viewModel),
              ),
              child: const Text('Abrir Modal'),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Modal'));
        await tester.pumpAndSettle();

        // Select specialty in the DropdownButton
        await tester.tap(find.byType(DropdownButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dermatología').last);
        await tester.pumpAndSettle();
        expect(viewModel.selectedSpecialty, equals('Dermatología'));

        // Select the second practitioner (who has Dermatología in specialties)
        await tester.ensureVisible(find.text('Dra. Laura Paez'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dra. Laura Paez'));
        await tester.pump();
        expect(viewModel.selectedDoctor, equals(TestFixtures.doctor2));

        // Select 15:00 HS time slot
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pumpAndSettle();
        await tester.tap(find.text('15:00 HS'));
        await tester.pump();
        expect(viewModel.selectedTime, equals('15:00 HS'));

        // Open confirmation modal with detailed summary
        await tester.tap(find.text('Confirmar y Agendar Turno'));
        await tester.pumpAndSettle();

        expect(find.text('Resumen de Turno'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsAtLeast(1));
        expect(find.text('MN 158902'), findsAtLeast(1));

        // Confirm in the confirmation modal
        await tester.tap(find.text('Confirmar Reserva'));
        await tester.pumpAndSettle();

        verify(
          () => mockRepository.bookAppointment(
            doctor: TestFixtures.doctor2,
            dateTime: '21 / 08 / 2026 - 15:00 HS',
            patientId: any(named: 'patientId'),
            reason: any(named: 'reason'),
          ),
        ).called(1);

        // Verify the modal closed and displayed the success toast
        expect(find.text('Solicitar Nuevo Turno'), findsNothing);
        expect(
          find.text(
            '¡Turno solicitado con éxito! Te enviamos la confirmación.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AppointmentModal simula transiciones de ciclo de vida (resumed, inactive, hidden) para guardar borrador de reserva',
      (tester) async {
        await tester.pumpApp(AppointmentModal(viewModel: viewModel));

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();

        expect(find.text('Solicitar Nuevo Turno'), findsOneWidget);
      },
    );

    testWidgets(
      'C07: al confirmar reserva sin permiso de notificaciones solicita permiso y muestra aviso discreto sin bloquear',
      (tester) async {
        final mockNotificationRepo = MockNotificationRepository();
        when(() => mockNotificationRepo.areNotificationsEnabled())
            .thenAnswer((_) async => false);
        when(() => mockNotificationRepo.requestNotificationPermission())
            .thenAnswer((_) async => false);

        final customViewModel = AppointmentViewModel(
          repository: mockRepository,
          notificationRepository: mockNotificationRepo,
          initialDate: DateTime(2026, 8, 21),
        );
        await customViewModel.load();
        customViewModel.selectSpecialty('Cardiología');
        customViewModel.selectDoctor(TestFixtures.doctor1);
        await tester.pump();

        when(
          () => mockRepository.bookAppointment(
            doctor: any(named: 'doctor'),
            dateTime: any(named: 'dateTime'),
            patientId: any(named: 'patientId'),
            reason: any(named: 'reason'),
          ),
        ).thenAnswer((_) async => TestFixtures.upcomingAppointment);

        await tester.pumpApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => AppointmentModal(viewModel: customViewModel),
              ),
              child: const Text('Abrir Modal'),
            ),
          ),
        );

        await tester.tap(find.text('Abrir Modal'));
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirmar y Agendar Turno'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirmar Reserva'));
        await tester.pumpAndSettle();

        verify(() => mockNotificationRepo.requestNotificationPermission())
            .called(1);
        expect(find.text('Solicitar Nuevo Turno'), findsNothing);
        expect(
          find.text(
            'Turno confirmado. Sin permiso de notificaciones, verás el recordatorio dentro de la app.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
