import 'package:clinica_vitalis_app/core/services/clinical_event_bus.dart';
import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClinicalEventBus', () {
    late ClinicalEventBus eventBus;

    setUp(() {
      eventBus = ClinicalEventBus();
    });

    tearDown(() async {
      await eventBus.dispose();
    });

    test(
      'emite y recibe eventos en la suscripción filtrada por tipo on<T>()',
      () async {
        final emittedEvents = <AppointmentCancelled>[];

        final subscription = eventBus.on<AppointmentCancelled>().listen(
          emittedEvents.add,
        );

        eventBus.emit(const AppointmentBooked('turno_1'));
        eventBus.emit(const AppointmentCancelled('turno_2'));
        eventBus.emit(const SessionExpired());
        eventBus.emit(const AppointmentCancelled('turno_3'));

        await pumpEventQueue();

        expect(
          emittedEvents,
          equals([
            const AppointmentCancelled('turno_2'),
            const AppointmentCancelled('turno_3'),
          ]),
        );

        await subscription.cancel();
      },
    );

    test(
      'soporta múltiples suscriptores simultáneos (broadcast stream)',
      () async {
        final list1 = <SessionExpired>[];
        final list2 = <SessionExpired>[];

        final sub1 = eventBus.on<SessionExpired>().listen(list1.add);
        final sub2 = eventBus.on<SessionExpired>().listen(list2.add);

        eventBus.emit(const SessionExpired());

        await pumpEventQueue();

        expect(list1, equals([const SessionExpired()]));
        expect(list2, equals([const SessionExpired()]));

        await sub1.cancel();
        await sub2.cancel();
      },
    );

    test(
      'no falla al emitir eventos si el bus ya fue cerrado con dispose()',
      () async {
        await eventBus.dispose();

        expect(
          () => eventBus.emit(const AppointmentCancelled('turno_99')),
          returnsNormally,
        );
      },
    );

    test('cierra el stream correctamente al invocar dispose()', () async {
      var isDone = false;

      final sub = eventBus.on<ClinicalEvent>().listen(
        (_) {},
        onDone: () {
          isDone = true;
        },
      );

      await eventBus.dispose();
      await pumpEventQueue();

      expect(isDone, isTrue);
      await sub.cancel();
    });
  });
}
