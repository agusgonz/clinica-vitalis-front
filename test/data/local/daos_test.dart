import 'package:clinica_vitalis_app/data/local/appointments_dao.dart';
import 'package:clinica_vitalis_app/data/local/clinical_drafts_dao.dart';
import 'package:clinica_vitalis_app/data/local/database_helper.dart';
import 'package:clinica_vitalis_app/data/local/medical_documents_dao.dart';
import 'package:clinica_vitalis_app/data/local/notifications_dao.dart';
import 'package:clinica_vitalis_app/domain/models/app_notification.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('SQLite Parameterized DAOs (inMemoryDatabasePath)', () {
    late DatabaseHelper dbHelper;
    late AppointmentsDao appointmentsDao;
    late MedicalDocumentsDao medicalDocumentsDao;
    late ClinicalDraftsDao clinicalDraftsDao;
    late NotificationsDao notificationsDao;

    setUp(() async {
      dbHelper = DatabaseHelper(
        factory: databaseFactoryFfi,
        databaseName: inMemoryDatabasePath,
        singleInstance: false,
        isWebOverride: false,
      );
      await dbHelper.database;
      appointmentsDao = AppointmentsDao(dbHelper);
      medicalDocumentsDao = MedicalDocumentsDao(dbHelper);
      clinicalDraftsDao = ClinicalDraftsDao(dbHelper);
      notificationsDao = NotificationsDao(dbHelper);
    });

    tearDown(() async {
      await dbHelper.close();
    });

    test(
      'AppointmentsDao ejecuta CRUD, booleanos INTEGER y timestamps',
      () async {
        final now = DateTime(2026, 11, 20, 14, 0);
        final scheduled = DateTime(2026, 11, 25, 10, 30);

        await appointmentsDao.upsertAll([
          CachedAppointmentRecord(
            id: 'appt_1',
            patientId: 'pac_1',
            doctorId: 'doc_1',
            doctorName: 'Dr. Gregory House',
            branch: 'Sede Central',
            dateTime: '25/11/2026 - 10:30 hs',
            status: 'booked',
            isUpcoming: true,
            scheduledAt: scheduled,
            updatedAt: now,
            encryptedPayload: 'cipher_1',
          ),
          CachedAppointmentRecord(
            id: 'appt_2',
            patientId: 'pac_1',
            doctorId: 'doc_2',
            doctorName: 'Dra. Laura Paez',
            branch: 'Sede Norte',
            dateTime: '10/10/2026 - 09:00 hs',
            status: 'attended',
            isUpcoming: false,
            scheduledAt: null,
            updatedAt: now.subtract(const Duration(days: 1)),
            encryptedPayload: 'cipher_2',
          ),
        ]);

        final all = await appointmentsDao.getAll();
        expect(all, hasLength(2));

        final upcoming = await appointmentsDao.getByPatientId(
          'pac_1',
          onlyUpcoming: true,
        );
        expect(upcoming, hasLength(1));
        expect(upcoming.first.id, equals('appt_1'));
        expect(upcoming.first.isUpcoming, isTrue);
        expect(upcoming.first.scheduledAt, equals(scheduled));

        final attended = await appointmentsDao.getByStatus('attended');
        expect(attended, hasLength(1));
        expect(attended.first.id, equals('appt_2'));
        expect(attended.first.isUpcoming, isFalse);

        await appointmentsDao.deleteById('appt_1');
        expect(await appointmentsDao.getById('appt_1'), isNull);
        expect(await appointmentsDao.getAll(), hasLength(1));

        await appointmentsDao.clear();
        expect(await appointmentsDao.getAll(), isEmpty);
      },
    );

    test(
      'MedicalDocumentsDao ejecuta CRUD y filtros por tipo y paciente',
      () async {
        final now = DateTime(2026, 11, 20, 16, 0);
        await medicalDocumentsDao.replaceAll([
          CachedMedicalDocumentRecord(
            id: 'doc_1',
            patientId: 'pac_1',
            docType: 'prescription',
            title: 'Ibuprofeno 600mg',
            documentDate: '18/11/2026',
            isCritical: true,
            updatedAt: now,
            encryptedPayload: 'enc_doc_1',
          ),
          CachedMedicalDocumentRecord(
            id: 'doc_2',
            patientId: 'pac_2',
            docType: 'labTest',
            title: 'Hemograma completo',
            documentDate: '19/11/2026',
            isCritical: false,
            updatedAt: now,
            encryptedPayload: 'enc_doc_2',
          ),
        ]);

        final prescriptions = await medicalDocumentsDao.getByType(
          'prescription',
        );
        expect(prescriptions, hasLength(1));
        expect(prescriptions.first.isCritical, isTrue);

        final pac2Docs = await medicalDocumentsDao.getByPatientId('pac_2');
        expect(pac2Docs, hasLength(1));
        expect(pac2Docs.first.title, equals('Hemograma completo'));
        expect(pac2Docs.first.isCritical, isFalse);

        await medicalDocumentsDao.clear();
        expect(await medicalDocumentsDao.getAll(), isEmpty);
      },
    );

    test('ClinicalDraftsDao preserva enteros como double via num.toDouble() y estado sync', () async {
      final db = (await dbHelper.database)!;
      final now = DateTime(2026, 11, 20, 17, 15);

      // Insert integer literals into REAL columns to verify `(row[...] as num).toDouble()`.
      await db.insert(DatabaseHelper.tableClinicalDrafts, {
        'draft_key': 'encounter_99',
        'appointment_id': '99',
        'patient_id': 'pac_1',
        'systolic_pressure': 120,
        'diastolic_pressure': 80,
        'weight': 70,
        'temperature': 37,
        'is_synced': 0,
        'updated_at': now.millisecondsSinceEpoch,
        'encrypted_payload': 'cipher_soap',
      });

      final loaded = await clinicalDraftsDao.getByKey('encounter_99');
      expect(loaded, isNotNull);
      expect(loaded!.weight, equals(70.0));
      expect(loaded.temperature, equals(37.0));
      expect(loaded.isSynced, isFalse);

      final pending = await clinicalDraftsDao.getPendingUnsynced();
      expect(pending, hasLength(1));

      await clinicalDraftsDao.markSynced('encounter_99', synced: true);
      final afterSync = await clinicalDraftsDao.getByAppointmentId('99');
      expect(afterSync!.isSynced, isTrue);
      expect(await clinicalDraftsDao.getPendingUnsynced(), isEmpty);
    });

    test(
      'NotificationsDao ejecuta CRUD, unread query y markAsRead parametrizado',
      () async {
        final now = DateTime(2026, 11, 20, 18, 0);
        await notificationsDao.replaceAll([
          CachedNotificationRecord(
            id: 'n1',
            title: 'Turno confirmado',
            message: 'Mañana 10:00 hs',
            dateLabel: 'Hoy',
            type: NotificationType.appointmentReminder.name,
            isRead: false,
            receivedAt: now,
          ),
          CachedNotificationRecord(
            id: 'n2',
            title: 'Resultado',
            message: 'Laboratorio listo',
            dateLabel: 'Ayer',
            type: NotificationType.resultAvailable.name,
            isRead: true,
            receivedAt: now.subtract(const Duration(hours: 2)),
          ),
        ]);

        final unread = await notificationsDao.getUnread();
        expect(unread, hasLength(1));
        expect(unread.first.id, equals('n1'));

        await notificationsDao.markAsRead('n1');
        expect(await notificationsDao.getUnread(), isEmpty);

        final readRecord = await notificationsDao.getById('n1');
        expect(readRecord!.isRead, isTrue);
        expect(
          readRecord.toDomain().type,
          equals(NotificationType.appointmentReminder),
        );
      },
    );

    test('previene inyección SQL con parámetros "?" y whereArgs', () async {
      final now = DateTime(2026, 11, 20, 19, 0);
      await appointmentsDao.upsertAll([
        CachedAppointmentRecord(
          id: 'appt_safe',
          patientId: "D'Ambrosio",
          doctorId: 'doc_1',
          doctorName: 'Dr. House',
          branch: 'Central',
          dateTime: '22/11/2026 - 10:00 hs',
          status: 'booked',
          isUpcoming: true,
          updatedAt: now,
          encryptedPayload: 'cipher_safe',
        ),
      ]);

      const injectionPayloads = [
        "x' OR '1'='1",
        "'; DROP TABLE appointments_cache; --",
        "appt_safe' OR 1=1 --",
      ];

      for (final malicious in injectionPayloads) {
        expect(await appointmentsDao.getById(malicious), isNull);
        expect(await appointmentsDao.getByPatientId(malicious), isEmpty);
        expect(await medicalDocumentsDao.getByType(malicious), isEmpty);
        expect(await clinicalDraftsDao.getByKey(malicious), isNull);
        expect(await notificationsDao.getById(malicious), isNull);
      }

      // Verify table integrity remained intact and exact apostrophe literal works.
      final exactMatch = await appointmentsDao.getByPatientId("D'Ambrosio");
      expect(exactMatch, hasLength(1));
      expect(exactMatch.first.id, equals('appt_safe'));
    });
  });
}
