import 'dart:async';

import 'package:clinica_vitalis_app/domain/models/doctor_schedule.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_schedule_view_model.dart';
import 'package:clinica_vitalis_app/ui/doctors/widgets/doctor_schedule_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('DoctorScheduleModal', () {
    late MockAppointmentRepository mockRepository;
    late DoctorScheduleViewModel viewModel;

    final testSchedules = [
      const DoctorSchedule(
        id: 'sch_1',
        doctorId: 'doc_1',
        dayOfWeek: 1, // Lunes
        startTime: '08:00',
        endTime: '13:00',
        office: 'Consultorio 304',
      ),
      const DoctorSchedule(
        id: 'sch_2',
        doctorId: 'doc_2',
        dayOfWeek: 2, // Martes
        startTime: '14:00',
        endTime: '18:00',
        office: 'Consultorio 102',
      ),
    ];

    setUp(() async {
      mockRepository = MockAppointmentRepository();
      when(
        () => mockRepository.getAvailableDoctors(),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(() => mockRepository.getDoctorSchedules())
          .thenAnswer((_) async => testSchedules);

      viewModel = DoctorScheduleViewModel(repository: mockRepository);
      await viewModel.load();
    });

    testWidgets(
      'renderiza cabecera, conmutador de vista y grilla de agendas con consultorio',
      (tester) async {
        await tester.pumpApp(DoctorScheduleModal(viewModel: viewModel));

        expect(find.text('Agendas y Disponibilidad Médica'), findsOneWidget);
        expect(
          find.text('Supervisión de Franjas y Consultorios'),
          findsOneWidget,
        );
        expect(find.text('Grilla Horaria'), findsOneWidget);
        expect(find.text('Calendario Semanal'), findsOneWidget);

        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('Lunes'), findsOneWidget);
        expect(find.text('Cardiología • Consultorio 304'), findsOneWidget);
        expect(find.textContaining('08:00 - 13:00 hs'), findsOneWidget);

        expect(find.text('Dra. Laura Paez'), findsOneWidget);
        expect(find.text('Martes'), findsOneWidget);
        expect(find.text('Medicina General • Consultorio 102'), findsOneWidget);
      },
    );

    testWidgets(
      'permite agregar disponibilidad con profesional, día y franja horaria',
      (tester) async {
        const savedSchedule = DoctorSchedule(
          id: 'sch_new',
          doctorId: 'doc_1',
          dayOfWeek: 1,
          startTime: '08:00',
          endTime: '13:00',
          office: 'Consultorio 1',
        );
        const submittedSchedule = DoctorSchedule(
          id: '',
          doctorId: 'doc_1',
          dayOfWeek: 1,
          startTime: '08:00',
          endTime: '13:00',
          office: 'Consultorio 1',
        );
        when(
          () => mockRepository.saveDoctorSchedule(schedule: submittedSchedule),
        ).thenAnswer((_) async => savedSchedule);

        await tester.pumpApp(DoctorScheduleModal(viewModel: viewModel));
        await tester.tap(find.text('Agregar disponibilidad'));
        await tester.pumpAndSettle();

        expect(find.text('Agregar disponibilidad médica'), findsOneWidget);
        await tester.tap(find.text('Guardar horario'));
        await tester.pumpAndSettle();

        expect(viewModel.schedules, contains(savedSchedule));
        verify(
          () => mockRepository.saveDoctorSchedule(schedule: submittedSchedule),
        ).called(1);
      },
    );

    testWidgets(
      'conmuta a vista de calendario semanal y muestra los días con atención',
      (tester) async {
        await tester.pumpApp(DoctorScheduleModal(viewModel: viewModel));

        // Tap Weekly Calendar button
        await tester.tap(find.text('Calendario Semanal'));
        await tester.pumpAndSettle();

        expect(viewModel.viewMode, equals(ScheduleViewMode.weeklyCalendar));
        expect(find.text('Lunes'), findsOneWidget);
        expect(find.text('1 agenda'), findsWidgets);
        expect(find.text('Miércoles'), findsOneWidget);
        expect(find.text('Sin atención programada'), findsWidgets);
      },
    );

    testWidgets(
      'E10: muestra error con Reintentar al fallar carga y deshabilita Agregar disponibilidad mientras guarda',
      (tester) async {
        when(() => mockRepository.getDoctorSchedules())
            .thenThrow(Exception('Error de red'));

        final failingVm = DoctorScheduleViewModel(repository: mockRepository);
        await failingVm.load();

        await tester.pumpApp(DoctorScheduleModal(viewModel: failingVm));
        expect(find.text('Reintentar'), findsOneWidget);

        when(() => mockRepository.getDoctorSchedules())
            .thenAnswer((_) async => testSchedules);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);

        final saveCompleter = Completer<DoctorSchedule>();
        when(
          () =>
              mockRepository.saveDoctorSchedule(schedule: testSchedules.first),
        ).thenAnswer((_) => saveCompleter.future);

        unawaited(failingVm.saveSchedule(testSchedules.first));
        await tester.pump();

        final addButton = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Agregar disponibilidad'),
        );
        expect(addButton.onPressed, isNull);

        saveCompleter.complete(testSchedules.first);
        await tester.pumpAndSettle();

        final addButtonAfter = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Agregar disponibilidad'),
        );
        expect(addButtonAfter.onPressed, isNotNull);
      },
    );
  });
}
