import 'dart:async';
import 'dart:io';

import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/services/clinical_draft_storage.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/data/services/workmanager_task_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:workmanager/workmanager.dart';

import '../../helpers/fake_background_task_service.dart';
import '../../helpers/mocks.dart';

void main() {
  group('FakeBackgroundTaskService & BackgroundTaskService', () {
    late FakeBackgroundTaskService fakeService;

    setUp(() {
      fakeService = FakeBackgroundTaskService();
    });

    test('initialize incrementa contador de inicializacion', () async {
      await fakeService.initialize(() {});
      expect(fakeService.initializeCallCount, equals(1));
    });

    test(
      'registerPeriodicTask rechaza frecuencias menores a 15 minutos',
      () async {
        final success = await fakeService.registerPeriodicTask(
          uniqueName: 'task_1',
          taskName: 'sync',
          frequency: const Duration(minutes: 10),
        );

        expect(success, isFalse);
        expect(fakeService.periodicTasks, isEmpty);
      },
    );

    test(
      'registerPeriodicTask acepta frecuencias mayores o iguales a 15 minutos',
      () async {
        final success = await fakeService.registerPeriodicTask(
          uniqueName: 'task_2',
          taskName: 'sync',
          frequency: const Duration(minutes: 15),
        );

        expect(success, isTrue);
        expect(fakeService.periodicTasks, hasLength(1));
      },
    );

    test('cancelTask elimina tarea especifica', () async {
      await fakeService.registerOneOffTask(
        uniqueName: 'task_3',
        taskName: 'retry',
      );
      expect(fakeService.oneOffTasks, hasLength(1));

      await fakeService.cancelTask('task_3');
      expect(fakeService.cancelledTasks, contains('task_3'));
      expect(fakeService.oneOffTasks, isEmpty);
    });

    test('cancelAllTasks limpia todas las tareas', () async {
      await fakeService.registerOneOffTask(
        uniqueName: 'task_4',
        taskName: 'retry',
      );
      await fakeService.cancelAllTasks();

      expect(fakeService.allTasksCancelled, isTrue);
      expect(fakeService.oneOffTasks, isEmpty);
      expect(fakeService.periodicTasks, isEmpty);
    });

    test(
      'registerPeriodicTask respeta restricciones de red y bateria',
      () async {
        await fakeService.registerPeriodicTask(
          uniqueName: 'task_constraints',
          taskName: 'sync',
          frequency: const Duration(minutes: 15),
          requiresNetworkConnected: true,
          requiresBatteryNotLow: true,
        );

        final task = fakeService.periodicTasks.first;
        expect(task['requiresNetworkConnected'], isTrue);
        expect(task['requiresBatteryNotLow'], isTrue);
      },
    );
  });

  group('executeBackgroundTask & isTransientNetworkError (Top-Level Dispatcher)', () {
    test('retorna true ante ejecucion exitosa', () async {
      final result = await executeBackgroundTask(
        'upload_soap_note',
        {'id': '123'},
        taskHandler: (name, data) async {
          // Succeeds without exceptions
        },
      );
      expect(result, isTrue);
    });

    test(
      'retorna false ante fallo de red transitorio (SocketException)',
      () async {
        final result = await executeBackgroundTask(
          'upload_soap_note',
          {'id': '123'},
          taskHandler: (name, data) async {
            throw const SocketException('No Internet access');
          },
        );
        expect(result, isFalse);
      },
    );

    test('retorna false ante TimeoutNetworkException', () async {
      final result = await executeBackgroundTask(
        'sync_appointments',
        null,
        taskHandler: (name, data) async {
          throw const TimeoutNetworkException();
        },
      );
      expect(result, isFalse);
    });

    test('retorna false ante ServerException (500)', () async {
      final result = await executeBackgroundTask(
        'periodic_sync',
        null,
        taskHandler: (name, data) async {
          throw const ServerException();
        },
      );
      expect(result, isFalse);
    });

    test(
      'retorna true ante error fatal / no recuperable (UnauthorizedException)',
      () async {
        final result = await executeBackgroundTask(
          'upload_soap_note',
          {'id': '123'},
          taskHandler: (name, data) async {
            throw const UnauthorizedException();
          },
        );
        expect(result, isTrue);
      },
    );

    test(
      'retorna true ante error fatal de formato (FormatException)',
      () async {
        final result = await executeBackgroundTask(
          'upload_soap_note',
          {'invalid': 'data'},
          taskHandler: (name, data) async {
            throw const FormatException('Payload invalido');
          },
        );
        expect(result, isTrue);
      },
    );

    test(
      'processDefaultTaskLogic procesa payload aislado sin variables de UI',
      () async {
        final encounterService = _FakeBackgroundEncounterService();
        final draftStorage = InMemoryClinicalDraftStorage();
        final result = await executeBackgroundTask(
          'upload_soap_note',
          {
            'patient_id': 'p1',
            'soap': {'subjective': 'Sintomas'},
          },
          draftStorageOverride: draftStorage,
          encounterServiceOverride: encounterService,
        );
        expect(result, isTrue);
        expect(encounterService.createdPayloads, hasLength(1));
      },
    );

    test('upload_soap_note no borra borrador y retorna false para reintento si accessToken es nulo o vacio', () async {
      final draftStorage = InMemoryClinicalDraftStorage();
      const draftPayload = '{"patient_id":"pac_1","reason":"Control"}';
      await draftStorage.saveDraft('pending_soap_encounter', draftPayload);
      final tokenStorage = MemoryAuthTokenStorage();

      final resultWithNullToken = await executeBackgroundTask(
        'upload_soap_note',
        null,
        draftStorageOverride: draftStorage,
        tokenStorageOverride: tokenStorage,
      );

      expect(resultWithNullToken, isFalse);
      expect(
        await draftStorage.loadDraft('pending_soap_encounter'),
        equals(draftPayload),
      );

      tokenStorage.token = '   ';
      final resultWithBlankToken = await executeBackgroundTask(
        'upload_soap_note',
        null,
        draftStorageOverride: draftStorage,
        tokenStorageOverride: tokenStorage,
      );

      expect(resultWithBlankToken, isFalse);
      expect(
        await draftStorage.loadDraft('pending_soap_encounter'),
        equals(draftPayload),
      );
    });

    test('processDefaultTaskLogic retorna true (fatal) ante payload invalido o ausente', () async {
      final result = await executeBackgroundTask(
        'upload_soap_note',
        null, // Sin inputData ni borrador persistido
      );
      expect(result, isTrue);
    });

    test('processDefaultTaskLogic envia borrador pendiente al servicio de encuentros y limpia almacenamiento', () async {
      final draftStorage = InMemoryClinicalDraftStorage();
      await draftStorage.saveDraft(
        'pending_soap_encounter',
        '{"patient_id":"pac_1","reason":"Control"}',
      );
      final encounterService = _FakeBackgroundEncounterService();

      await processDefaultTaskLogic(
        'upload_soap_note',
        null,
        draftStorageOverride: draftStorage,
        encounterServiceOverride: encounterService,
      );

      expect(encounterService.createdPayloads, hasLength(1));
      expect(encounterService.createdPayloads.single['patient_id'], 'pac_1');
      expect(await draftStorage.loadDraft('pending_soap_encounter'), isNull);
    });

    test('isTransientNetworkError clasifica correctamente excepciones de red vs fatales', () {
      expect(isTransientNetworkError(const SocketException('fail')), isTrue);
      expect(isTransientNetworkError(TimeoutException('timeout')), isTrue);
      expect(
        isTransientNetworkError(const NetworkConnectionException()),
        isTrue,
      );
      expect(isTransientNetworkError(const TimeoutNetworkException()), isTrue);
      expect(isTransientNetworkError(const ServerException()), isTrue);
      expect(
        isTransientNetworkError(
          const ApiException(message: 'Error 503', statusCode: 503),
        ),
        isTrue,
      );

      expect(isTransientNetworkError(const UnauthorizedException()), isFalse);
      expect(isTransientNetworkError(const ForbiddenException()), isFalse);
      expect(isTransientNetworkError(const NotFoundException()), isFalse);
      expect(isTransientNetworkError(const FormatException()), isFalse);
      expect(isTransientNetworkError(ArgumentError('invalid')), isFalse);
    });
  });

  group(
    'WorkmanagerTaskService Platform Compatibility (T012 - runsInBrowser)',
    () {
      test('en modo Web (runsInBrowser = true), registerPeriodicTask y registerOneOffTask retornan false', () async {
        final capabilities = AppCapabilities(isWeb: true);
        final taskService = WorkmanagerTaskService(capabilities: capabilities);

        final periodicSuccess = await taskService.registerPeriodicTask(
          uniqueName: 'p1',
          taskName: 'sync',
          frequency: const Duration(minutes: 15),
        );
        expect(periodicSuccess, isFalse);

        final oneOffSuccess = await taskService.registerOneOffTask(
          uniqueName: 'o1',
          taskName: 'upload',
        );
        expect(oneOffSuccess, isFalse);
      });

      test('WorkmanagerTaskService respeta requiresNetworkConnected en registerPeriodicTask y registerOneOffTask', () async {
        registerFallbackValue(ExistingPeriodicWorkPolicy.keep);
        registerFallbackValue(ExistingWorkPolicy.keep);
        registerFallbackValue(Constraints());

        final mockWorkmanager = _MockWorkmanager();
        when(
          () => mockWorkmanager.registerPeriodicTask(
            any(),
            any(),
            frequency: any(named: 'frequency'),
            existingWorkPolicy: any(named: 'existingWorkPolicy'),
            constraints: any(named: 'constraints'),
            inputData: any(named: 'inputData'),
          ),
        ).thenAnswer((_) async {});
        when(
          () => mockWorkmanager.registerOneOffTask(
            any(),
            any(),
            existingWorkPolicy: any(named: 'existingWorkPolicy'),
            constraints: any(named: 'constraints'),
            inputData: any(named: 'inputData'),
          ),
        ).thenAnswer((_) async {});

        final service = WorkmanagerTaskService(
          workmanager: mockWorkmanager,
          capabilities: AppCapabilities(isWeb: false),
        );

        await service.registerPeriodicTask(
          uniqueName: 'p_no_net',
          taskName: 'upload_soap_note',
          frequency: const Duration(minutes: 15),
          requiresNetworkConnected: false,
          requiresBatteryNotLow: false,
        );
        await service.registerOneOffTask(
          uniqueName: 'o_no_net',
          taskName: 'upload_soap_note',
          requiresNetworkConnected: false,
          requiresBatteryNotLow: true,
        );

        final periodicCaptured =
            verify(
                  () => mockWorkmanager.registerPeriodicTask(
                    'p_no_net',
                    'upload_soap_note',
                    frequency: const Duration(minutes: 15),
                    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
                    constraints: captureAny(named: 'constraints'),
                    inputData: any(named: 'inputData'),
                  ),
                ).captured.single
                as Constraints;
        expect(periodicCaptured.networkType, equals(NetworkType.notRequired));
        expect(periodicCaptured.requiresBatteryNotLow, isFalse);

        final oneOffCaptured =
            verify(
                  () => mockWorkmanager.registerOneOffTask(
                    'o_no_net',
                    'upload_soap_note',
                    existingWorkPolicy: ExistingWorkPolicy.keep,
                    constraints: captureAny(named: 'constraints'),
                    inputData: any(named: 'inputData'),
                  ),
                ).captured.single
                as Constraints;
        expect(oneOffCaptured.networkType, equals(NetworkType.notRequired));
        expect(oneOffCaptured.requiresBatteryNotLow, isTrue);

        final connectedConstraints = WorkmanagerTaskService.buildConstraints(
          requiresNetworkConnected: true,
          requiresBatteryNotLow: true,
        );
        expect(connectedConstraints.networkType, equals(NetworkType.connected));
      });

      test('processDefaultTaskLogic rechaza tareas sin implementacion sin borrar pending_sync_queue', () async {
        final draftStorage = InMemoryClinicalDraftStorage();
        await draftStorage.saveDraft('pending_sync_queue', '[{"id":"a1"}]');

        await expectLater(
          () => processDefaultTaskLogic(
            'sync_appointments',
            null,
            draftStorageOverride: draftStorage,
          ),
          throwsA(isA<UnsupportedError>()),
        );

        expect(
          await draftStorage.loadDraft('pending_sync_queue'),
          equals('[{"id":"a1"}]'),
        );
      });
    },
  );
}

class _MockWorkmanager extends Mock implements Workmanager {}

class _FakeBackgroundEncounterService implements ClinicalEncounterService {
  final List<Map<String, dynamic>> createdPayloads = [];

  @override
  Future<Map<String, dynamic>> createEncounter({
    required Map<String, dynamic> encounterData,
  }) async {
    createdPayloads.add(encounterData);
    return {...encounterData, '_id': 'enc_bg_1'};
  }

  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async => const [];
}
