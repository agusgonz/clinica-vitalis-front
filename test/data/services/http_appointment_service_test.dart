import 'dart:convert';
import 'dart:typed_data';

import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/services/http_appointment_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('HttpAppointmentService', () {
    test(
      'getAvailableDoctors queries GET /practitioners and unwraps list',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {
                '_id': 'doc_1',
                'firstName': 'René',
                'lastName': 'Favaloro',
                'licenseNumber': 'MN-45678',
                'specialties': ['Cardiología', 'Cirugía Cardiovascular'],
                'isActive': true,
              },
            ],
          });
        });

        final service = HttpAppointmentService(apiClient: client);
        final doctors = await service.getAvailableDoctors();

        expect(captured.method, equals('GET'));
        expect(captured.path, equals('/practitioners'));
        expect(captured.queryParameters['isActive'], isTrue);
        expect(doctors, hasLength(1));
        expect(doctors.first['_id'], equals('doc_1'));
      },
    );

    test(
      'getSpecialties derives sorted unique specialties from practitioners',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {
                '_id': 'doc_1',
                'specialties': ['Pediatría', 'Cardiología'],
              },
              {
                '_id': 'doc_2',
                'specialties': ['Cardiología', 'Dermatología'],
              },
            ],
          });
        });

        final service = HttpAppointmentService(apiClient: client);
        final specialties = await service.getSpecialties();

        expect(
          specialties,
          equals(['Cardiología', 'Dermatología', 'Pediatría']),
        );
      },
    );

    test('getAvailableTimeSlots normalizes date to YYYY-MM-DD and queries /availability', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': [
            {
              'startTime': '08:00',
              'endTime': '08:30',
              'office': 'Consultorio 101',
              'available': true,
            },
          ],
        });
      });

      final service = HttpAppointmentService(apiClient: client);
      final slots = await service.getAvailableTimeSlots(
        doctorId: 'doc_1',
        date: '21 / 08 / 2026',
      );

      expect(captured.method, equals('GET'));
      expect(captured.path, equals('/availability'));
      expect(captured.queryParameters['practitionerId'], equals('doc_1'));
      expect(captured.queryParameters['date'], equals('2026-08-21'));
      expect(slots, hasLength(1));
      expect(slots.first['startTime'], equals('08:00'));
    });

    test('getScheduledAppointments queries GET /appointments/my', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': [
            {
              '_id': 'cita_1',
              'status': 'booked',
              'date': '2026-11-09',
              'startTime': '08:00',
              'endTime': '08:30',
            },
          ],
        });
      });

      final service = HttpAppointmentService(apiClient: client);
      final appointments = await service.getScheduledAppointments();

      expect(captured.method, equals('GET'));
      expect(captured.path, equals('/appointments/my'));
      expect(appointments, hasLength(1));
      expect(appointments.first['status'], equals('booked'));
    });

    test(
      'createAppointment posts English payload to POST /appointments',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'data': {
              '_id': 'cita_new',
              'practitionerId': 'doc_1',
              'date': '2026-11-09',
              'startTime': '08:00',
              'endTime': '08:30',
              'status': 'booked',
            },
          }, statusCode: 201);
        });

        final service = HttpAppointmentService(apiClient: client);
        final created = await service.createAppointment(
          appointmentData: {
            'practitionerId': 'doc_1',
            'date': '2026-11-09',
            'startTime': '08:00',
            'endTime': '08:30',
            'specialty': 'Cardiología',
            'office': 'Consultorio 101',
          },
        );

        expect(captured.method, equals('POST'));
        expect(captured.path, equals('/appointments'));
        expect(
          captured.data,
          equals({
            'practitionerId': 'doc_1',
            'date': '2026-11-09',
            'startTime': '08:00',
            'endTime': '08:30',
            'specialty': 'Cardiología',
            'office': 'Consultorio 101',
          }),
        );
        expect(created['_id'], equals('cita_new'));
      },
    );

    test('cancelAppointment calls PATCH /appointments/:id/cancel', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {'_id': 'cita_1', 'status': 'cancelled'},
        });
      });

      final service = HttpAppointmentService(apiClient: client);
      final result = await service.cancelAppointment(appointmentId: 'cita_1');

      expect(captured.method, equals('PATCH'));
      expect(captured.path, equals('/appointments/cita_1/cancel'));
      expect(captured.data, isNull);
      expect(result['status'], equals('cancelled'));
    });

    test(
      'cancelAppointment sends cancellationReason when provided',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {'_id': 'cita_1', 'status': 'cancelled'},
          });
        });

        final service = HttpAppointmentService(apiClient: client);
        await service.cancelAppointment(
          appointmentId: 'cita_1',
          cancellationReason: 'Paciente reprogramó por viaje',
        );

        expect(captured.method, equals('PATCH'));
        expect(captured.path, equals('/appointments/cita_1/cancel'));
        expect(
          captured.data,
          equals({'cancellationReason': 'Paciente reprogramó por viaje'}),
        );
      },
    );

    test('getScheduledAppointments calls GET /appointments when preferGlobalAppointments is true', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': [
            {'_id': 'appt_global', 'status': 'booked'},
          ],
        });
      });

      final service = HttpAppointmentService(
        apiClient: client,
        preferGlobalAppointments: () => true,
      );
      final list = await service.getScheduledAppointments();

      expect(captured.method, equals('GET'));
      expect(captured.path, equals('/appointments'));
      expect(captured.queryParameters['limit'], equals(100));
      expect(list.single['_id'], equals('appt_global'));
    });

    test('getScheduledAppointments falls back from /appointments/my to /appointments on 403', () async {
      final paths = <String>[];
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        paths.add(options.path);
        if (options.path == '/appointments/my') {
          return _jsonResponse({
            'status': 'fail',
            'statusCode': 403,
            'message': 'Forbidden',
          }, statusCode: 403);
        }
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': [
            {'_id': 'appt_fallback', 'status': 'booked'},
          ],
        });
      });

      final service = HttpAppointmentService(apiClient: client);
      final list = await service.getScheduledAppointments();

      expect(paths, equals(['/appointments/my', '/appointments']));
      expect(list.single['_id'], equals('appt_fallback'));
    });

    test('getScheduledAppointments unwraps 403 on /appointments as ForbiddenException', () async {
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        return _jsonResponse({
          'status': 'fail',
          'statusCode': 403,
          'message': 'Forbidden for practitioner role',
        }, statusCode: 403);
      });

      final service = HttpAppointmentService(
        apiClient: client,
        preferGlobalAppointments: () => true,
      );

      await expectLater(
        service.getScheduledAppointments(),
        throwsA(isA<ForbiddenException>()),
      );
    });

    test(
      'createAppointment includes patientId when provided for admin booking',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'data': {'_id': 'cita_adm', 'patientId': 'pac_9'},
          }, statusCode: 201);
        });

        final service = HttpAppointmentService(apiClient: client);
        await service.createAppointment(
          appointmentData: {
            'patient_id': 'pac_9',
            'practitionerId': 'doc_1',
            'date': '2026-11-09',
            'startTime': '09:00',
            'endTime': '09:30',
            'specialty': 'Cardiología',
          },
        );

        expect(captured.data['patientId'], equals('pac_9'));
      },
    );

    test('saveDoctorSchedule posts availability to POST /practitioners/:id/availability', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 201,
          'data': {
            '_id': 'sch_1',
            'practitionerId': 'doc_1',
            'dayOfWeek': 1,
            'startTime': '08:00',
            'endTime': '12:00',
            'slotDurationMinutes': 30,
            'office': 'Consultorio 101',
            'isActive': true,
          },
        }, statusCode: 201);
      });

      final service = HttpAppointmentService(apiClient: client);
      final saved = await service.saveDoctorSchedule(
        scheduleData: {
          'id': '',
          'practitionerId': 'doc_1',
          'dayOfWeek': 1,
          'startTime': '08:00',
          'endTime': '12:00',
          'slotDurationMinutes': 30,
          'office': 'Consultorio 101',
          'isActive': true,
        },
      );

      expect(captured.method, equals('POST'));
      expect(captured.path, equals('/practitioners/doc_1/availability'));
      expect(
        captured.data,
        equals({
          'dayOfWeek': 1,
          'startTime': '08:00',
          'endTime': '12:00',
          'slotDurationMinutes': 30,
          'office': 'Consultorio 101',
          'isActive': true,
        }),
      );
      expect(saved['_id'], equals('sch_1'));
    });

    test(
      'rescheduleOrUpdateAppointment calls PATCH /appointments/:id',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              '_id': 'cita_1',
              'date': '2026-12-01',
              'startTime': '11:00',
              'endTime': '11:30',
              'office': 'Consultorio 202',
              'status': 'booked',
            },
          });
        });

        final service = HttpAppointmentService(apiClient: client);
        final updated = await service.rescheduleOrUpdateAppointment(
          appointmentId: 'cita_1',
          updates: {
            'date': '01/12/2026',
            'startTime': '11:00',
            'endTime': '11:30',
            'practitionerId': 'doc_2',
            'office': 'Consultorio 202',
            'specialty': 'Cardiología',
            'status': 'booked',
          },
        );

        expect(captured.method, equals('PATCH'));
        expect(captured.path, equals('/appointments/cita_1'));
        expect(
          captured.data,
          equals({
            'date': '2026-12-01',
            'startTime': '11:00',
            'endTime': '11:30',
            'practitionerId': 'doc_2',
            'office': 'Consultorio 202',
            'specialty': 'Cardiología',
            'status': 'booked',
          }),
        );
        expect(updated['_id'], equals('cita_1'));
      },
    );

    test(
      'rescheduleOrUpdateAppointment throws ConflictException on HTTP 409',
      () async {
        final client = ApiClient(
          baseUrl: 'http://localhost:3000/api/v1',
          interceptors: [ErrorInterceptor()],
        );
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'fail',
            'statusCode': 409,
            'message': 'El horario ya está ocupado.',
          }, statusCode: 409);
        });

        final service = HttpAppointmentService(apiClient: client);
        await expectLater(
          () => service.rescheduleOrUpdateAppointment(
            appointmentId: 'cita_1',
            updates: {'date': '2026-12-01', 'startTime': '11:00'},
          ),
          throwsA(
            isA<ConflictException>().having(
              (e) => e.message,
              'message',
              'El horario ya está ocupado.',
            ),
          ),
        );
      },
    );

    test('createPractitioner, updatePractitioner, getPractitionerById and getPractitionerAvailability call expected endpoints', () async {
      final captured = <RequestOptions>[];
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured.add(options);
        if (options.method == 'POST' && options.path == '/practitioners') {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'data': {
              '_id': 'doc_99',
              'firstName': 'Ana',
              'lastName': 'Molina',
              'licenseNumber': 'MN-9900',
              'specialties': ['Pediatría'],
              'isActive': true,
            },
          }, statusCode: 201);
        }
        if (options.method == 'PUT' &&
            options.path == '/practitioners/doc_99') {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              '_id': 'doc_99',
              'firstName': 'Ana',
              'lastName': 'Molina',
              'isActive': false,
            },
          });
        }
        if (options.method == 'GET' &&
            options.path == '/practitioners/doc_99') {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {'_id': 'doc_99', 'firstName': 'Ana'},
          });
        }
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': [
            {
              '_id': 'sch_9',
              'practitionerId': 'doc_99',
              'dayOfWeek': 2,
              'startTime': '09:00',
              'endTime': '13:00',
            },
          ],
        });
      });

      final service = HttpAppointmentService(apiClient: client);
      final created = await service.createPractitioner(
        practitionerData: {
          'email': 'Ana@Vitalis.com',
          'password': 'Password123!',
          'licenseNumber': 'MN-9900',
          'firstName': 'Ana',
          'lastName': 'Molina',
          'specialties': ['Pediatría'],
          'isActive': true,
        },
      );
      final updated = await service.updatePractitioner(
        practitionerId: 'doc_99',
        practitionerData: {'isActive': false},
      );
      final fetched = await service.getPractitionerById(
        practitionerId: 'doc_99',
      );
      final availability = await service.getPractitionerAvailability(
        practitionerId: 'doc_99',
      );

      expect(captured[0].method, equals('POST'));
      expect(captured[0].path, equals('/practitioners'));
      expect(captured[0].data['email'], equals('ana@vitalis.com'));
      expect(created['_id'], equals('doc_99'));

      expect(captured[1].method, equals('PUT'));
      expect(captured[1].path, equals('/practitioners/doc_99'));
      expect(updated['isActive'], isFalse);

      expect(captured[2].method, equals('GET'));
      expect(captured[2].path, equals('/practitioners/doc_99'));
      expect(fetched['_id'], equals('doc_99'));

      expect(captured[3].method, equals('GET'));
      expect(captured[3].path, equals('/practitioners/doc_99/availability'));
      expect(availability, hasLength(1));
    });

    test('rescheduleOrUpdateAppointment supports partial status-only PATCH /appointments/:id', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {'_id': 'cita_9', 'status': 'attended'},
        });
      });

      final service = HttpAppointmentService(apiClient: client);
      final res = await service.rescheduleOrUpdateAppointment(
        appointmentId: 'cita_9',
        updates: {'status': 'attended'},
      );

      expect(captured.method, equals('PATCH'));
      expect(captured.path, equals('/appointments/cita_9'));
      expect(captured.data, equals({'status': 'attended'}));
      expect(res['status'], equals('attended'));
    });

    test(
      'createPractitioner normaliza respuesta anidada {practitioner, user} y completa campos desde payload',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'message': 'Healthcare practitioner registered successfully',
            'data': {
              'practitioner': {
                '_id': '6b034c8457793c57593db011',
                'userId': '6b034c8457793c57593db010',
                'licenseNumber': '458954',
                'specialties': ['Cardiología'],
                'isActive': true,
              },
              'user': {
                '_id': '6b034c8457793c57593db010',
                'role': 'practitioner',
                'isActive': true,
              },
            },
          }, statusCode: 201);
        });

        final service = HttpAppointmentService(apiClient: client);
        final created = await service.createPractitioner(
          practitionerData: {
            'email': 'nico@vitalis.com',
            'password': 'Password123!',
            'licenseNumber': '458954',
            'firstName': 'Nico',
            'lastName': 'Porr',
            'specialties': ['Cardiología'],
            'isActive': true,
          },
        );

        expect(created['_id'], equals('6b034c8457793c57593db011'));
        expect(created['firstName'], equals('Nico'));
        expect(created['lastName'], equals('Porr'));
        expect(created['licenseNumber'], equals('458954'));
        expect(created['specialties'], equals(['Cardiología']));
        expect(created['isActive'], isTrue);
      },
    );

    test(
      'getAvailableDoctors aplana datos de nombre desde userId populado',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {
                '_id': 'prac_1',
                'userId': {
                  '_id': 'usr_1',
                  'firstName': 'Nico',
                  'lastName': 'Porr',
                  'email': 'nico@vitalis.com',
                },
                'licenseNumber': '458954',
                'specialties': ['Cardiología'],
                'isActive': true,
              },
            ],
          });
        });

        final service = HttpAppointmentService(apiClient: client);
        final doctors = await service.getAvailableDoctors();

        expect(doctors, hasLength(1));
        expect(doctors.first['_id'], equals('prac_1'));
        expect(doctors.first['firstName'], equals('Nico'));
        expect(doctors.first['lastName'], equals('Porr'));
        expect(doctors.first['specialties'], equals(['Cardiología']));
      },
    );

    test(
      'getScheduledAppointments calls GET /practitioners/me/appointments when preferPractitionerAppointments is true',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {'_id': 'appt_prac_1', 'status': 'booked'},
            ],
          });
        });

        final service = HttpAppointmentService(
          apiClient: client,
          preferPractitionerAppointments: () => true,
        );
        final list = await service.getScheduledAppointments();

        expect(captured.method, equals('GET'));
        expect(captured.path, equals('/practitioners/me/appointments'));
        expect(captured.queryParameters['limit'], equals(100));
        expect(list.single['_id'], equals('appt_prac_1'));
      },
    );

    test(
      'cancelAppointment unwraps HTTP 403 as ForbiddenException',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'fail',
            'statusCode': 403,
            'message': 'No autorizado para cancelar este turno',
          }, statusCode: 403);
        });

        final service = HttpAppointmentService(apiClient: client);

        await expectLater(
          service.cancelAppointment(appointmentId: 'cita_1'),
          throwsA(
            isA<ForbiddenException>().having(
              (e) => e.message,
              'message',
              'No autorizado para cancelar este turno',
            ),
          ),
        );
      },
    );
  });
}
