import 'package:clinica_vitalis_app/ui/admin/view_models/admin_home_view_model.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('AdminHomeViewModel', () {
    late MockPatientRepository patientRepository;
    late MockAppointmentRepository appointmentRepository;
    late AdminHomeViewModel viewModel;

    setUp(() {
      patientRepository = MockPatientRepository();
      appointmentRepository = MockAppointmentRepository();
      viewModel = AdminHomeViewModel(
        patientRepository: patientRepository,
        appointmentRepository: appointmentRepository,
      );
    });

    test('carga resumen de pacientes, profesionales y turnos', () async {
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(
        () => appointmentRepository.getAvailableDoctors(),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(() => appointmentRepository.getScheduledAppointments()).thenAnswer(
        (_) async => [
          TestFixtures.upcomingAppointment,
          TestFixtures.finishedAppointment,
        ],
      );

      await viewModel.load();

      expect(viewModel.status, LoadingStatus.success);
      expect(viewModel.patients, [TestFixtures.patient]);
      expect(viewModel.doctors, [TestFixtures.doctor1, TestFixtures.doctor2]);
      expect(viewModel.appointments.length, 2);
      expect(viewModel.activeDoctorsCount, 2);
      expect(viewModel.pendingAppointmentsCount, 1);
    });

    test('publica error si falla una consulta del resumen', () async {
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenThrow(StateError('offline'));
      when(() => appointmentRepository.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

      await viewModel.load();

      expect(viewModel.status, LoadingStatus.error);
      expect(viewModel.errorMessage, isNotNull);
    });
  });
}
