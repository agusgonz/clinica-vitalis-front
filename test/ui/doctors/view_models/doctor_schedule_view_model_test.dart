import 'package:clinica_vitalis_app/domain/models/doctor_schedule.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_schedule_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('DoctorScheduleViewModel', () {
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

    setUp(() {
      mockRepository = MockAppointmentRepository();
      when(
        () => mockRepository.getAvailableDoctors(),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(() => mockRepository.getDoctorSchedules())
          .thenAnswer((_) async => testSchedules);

      viewModel = DoctorScheduleViewModel(repository: mockRepository);
    });

    test('estado inicial configurado correctamente', () {
      expect(viewModel.status, equals(LoadingStatus.initial));
      expect(viewModel.viewMode, equals(ScheduleViewMode.grid));
      expect(viewModel.doctors, isEmpty);
      expect(viewModel.schedules, isEmpty);
      expect(viewModel.selectedDoctor, isNull);
    });

    test('load() obtiene médicos y agendas y pasa a success', () async {
      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.doctors, hasLength(2));
      expect(viewModel.schedules, hasLength(2));
      expect(viewModel.filteredSchedules, hasLength(2));
    });

    test('selectDoctor filtra agendas por médico seleccionado', () async {
      await viewModel.load();

      viewModel.selectDoctor(TestFixtures.doctor1);
      expect(viewModel.selectedDoctor, equals(TestFixtures.doctor1));
      expect(viewModel.filteredSchedules, hasLength(1));
      expect(viewModel.filteredSchedules.first.doctorId, equals('doc_1'));

      viewModel.selectDoctor(null);
      expect(viewModel.filteredSchedules, hasLength(2));
    });

    test('toggleViewMode conmuta entre grilla y calendario semanal', () {
      expect(viewModel.viewMode, equals(ScheduleViewMode.grid));

      viewModel.toggleViewMode(ScheduleViewMode.weeklyCalendar);
      expect(viewModel.viewMode, equals(ScheduleViewMode.weeklyCalendar));

      viewModel.toggleViewMode(ScheduleViewMode.grid);
      expect(viewModel.viewMode, equals(ScheduleViewMode.grid));
    });

    test(
      'saveSchedule persiste la agenda y actualiza el estado reactivo',
      () async {
        await viewModel.load();
        final changed = testSchedules.first.copyWith(
          startTime: '09:00',
          office: 'Consultorio 305',
        );
        when(() => mockRepository.saveDoctorSchedule(schedule: changed))
            .thenAnswer((_) async => changed);

        final saved = await viewModel.saveSchedule(changed);

        expect(saved, isTrue);
        expect(viewModel.status, LoadingStatus.success);
        expect(viewModel.schedules.first, changed);
        verify(() => mockRepository.saveDoctorSchedule(schedule: changed))
            .called(1);
      },
    );

    test(
      'schedulesForDay retorna las agendas para el día de la semana',
      () async {
        await viewModel.load();

        final monday = viewModel.schedulesForDay(1);
        expect(monday, hasLength(1));
        expect(monday.first.dayOfWeek, equals(1));

        final wednesday = viewModel.schedulesForDay(3);
        expect(wednesday, isEmpty);
      },
    );

    test('E09: load() y saveSchedule() exponen mensaje amigable al expirar timeout', () async {
      final slowVm = DoctorScheduleViewModel(
        repository: mockRepository,
        requestTimeout: const Duration(milliseconds: 15),
      );
      when(() => mockRepository.getAvailableDoctors()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return [TestFixtures.doctor1];
      });

      await slowVm.load();
      expect(slowVm.status, equals(LoadingStatus.error));
      expect(
        slowVm.errorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );

      when(
        () => mockRepository.saveDoctorSchedule(schedule: testSchedules.first),
      ).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return testSchedules.first;
      });

      final saved = await slowVm.saveSchedule(testSchedules.first);
      expect(saved, isFalse);
      expect(slowVm.status, equals(LoadingStatus.error));
      expect(
        slowVm.errorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );
    });
  });
}
