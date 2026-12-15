import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClinicalEvent', () {
    test(
      'AppointmentBooked tiene propiedades correctas e igualdad por valor',
      () {
        const event1 = AppointmentBooked('turno_101');
        const event2 = AppointmentBooked('turno_101');
        const event3 = AppointmentBooked('turno_102');

        expect(event1.appointmentId, equals('turno_101'));
        expect(event1, equals(event2));
        expect(event1.hashCode, equals(event2.hashCode));
        expect(event1, isNot(equals(event3)));
      },
    );

    test(
      'AppointmentCancelled tiene propiedades correctas e igualdad por valor',
      () {
        const event1 = AppointmentCancelled('turno_202');
        const event2 = AppointmentCancelled('turno_202');
        const event3 = AppointmentCancelled('turno_203');

        expect(event1.appointmentId, equals('turno_202'));
        expect(event1, equals(event2));
        expect(event1.hashCode, equals(event2.hashCode));
        expect(event1, isNot(equals(event3)));
      },
    );

    test('SessionExpired tiene igualdad por valor', () {
      const event1 = SessionExpired();
      const event2 = SessionExpired();

      expect(event1, equals(event2));
      expect(event1.hashCode, equals(event2.hashCode));
    });

    test(
      'PatientRegistered tiene propiedades correctas e igualdad por valor',
      () {
        const event1 = PatientRegistered('pac_001');
        const event2 = PatientRegistered('pac_001');

        expect(event1.patientId, equals('pac_001'));
        expect(event1, equals(event2));
        expect(event1.hashCode, equals(event2.hashCode));
      },
    );

    test(
      'MedicalRecordUpdated tiene propiedades correctas e igualdad por valor',
      () {
        const event1 = MedicalRecordUpdated('pac_002');
        const event2 = MedicalRecordUpdated('pac_002');

        expect(event1.patientId, equals('pac_002'));
        expect(event1, equals(event2));
        expect(event1.hashCode, equals(event2.hashCode));
      },
    );

    test('ClinicalEncounterCreated tiene propiedades correctas e igualdad por valor', () {
      const event1 = ClinicalEncounterCreated(
        encounterId: 'enc_001',
        patientId: 'pac_001',
      );
      const event2 = ClinicalEncounterCreated(
        encounterId: 'enc_001',
        patientId: 'pac_001',
      );

      expect(event1.encounterId, equals('enc_001'));
      expect(event1.patientId, equals('pac_001'));
      expect(event1, equals(event2));
      expect(event1.hashCode, equals(event2.hashCode));
    });

    test(
      'DoctorScheduleUpdated tiene propiedades correctas e igualdad por valor',
      () {
        const event1 = DoctorScheduleUpdated('doc_101');
        const event2 = DoctorScheduleUpdated('doc_101');

        expect(event1.doctorId, equals('doc_101'));
        expect(event1, equals(event2));
        expect(event1.hashCode, equals(event2.hashCode));
      },
    );

    test(
      'ExternalSyncRequested has expected properties and value equality',
      () {
        const event1 = ExternalSyncRequested(
          appointmentId: 'turno_300',
          patientId: 'pac_300',
          source: 'fcm',
        );
        const event2 = ExternalSyncRequested(
          appointmentId: 'turno_300',
          patientId: 'pac_300',
          source: 'fcm',
        );
        const event3 = ExternalSyncRequested();

        expect(event1.appointmentId, equals('turno_300'));
        expect(event1.patientId, equals('pac_300'));
        expect(event1.source, equals('fcm'));
        expect(event3.source, equals('push'));
        expect(event1, equals(event2));
        expect(event1.hashCode, equals(event2.hashCode));
        expect(event1, isNot(equals(event3)));
      },
    );

    test('soporta matching exhaustivo con switch por ser sealed class', () {
      final ClinicalEvent event = const ClinicalEncounterCreated(
        encounterId: 'enc_500',
        patientId: 'pac_500',
      );

      final result = switch (event) {
        AppointmentBooked(:final appointmentId) => 'Booked: $appointmentId',
        AppointmentCancelled(:final appointmentId) =>
          'Cancelled: $appointmentId',
        SessionExpired() => 'Expired',
        PatientRegistered(:final patientId) => 'Registered: $patientId',
        MedicalRecordUpdated(:final patientId) => 'Updated: $patientId',
        ClinicalEncounterCreated(:final encounterId, :final patientId) =>
          'Encounter: $encounterId for $patientId',
        DoctorScheduleUpdated(:final doctorId) => 'Schedule: $doctorId',
        ExternalSyncRequested(:final source) => 'Sync: $source',
      };

      expect(result, equals('Encounter: enc_500 for pac_500'));
    });
  });
}
