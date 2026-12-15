import 'package:clinica_vitalis_app/data/services/preferences_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('PreferencesService (SharedPreferencesAsync)', () {
    late PreferencesService service;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      service = PreferencesService();
    });

    test(
      'retorna valores por defecto centralizados cuando no hay datos',
      () async {
        expect(
          await service.getLastLoginEmail(),
          equals(PreferencesService.defaultLastLoginEmail),
        );
        expect(
          await service.getOnboardingSeen(),
          equals(PreferencesService.defaultOnboardingSeen),
        );
        expect(
          await service.getPreferredThemeMode(),
          equals(PreferencesService.defaultPreferredThemeMode),
        );
        expect(
          await service.getLastSyncAppointmentsMs(),
          equals(PreferencesService.defaultLastSyncMs),
        );
        expect(await service.getLastSyncAppointments(), isNull);
        expect(
          await service.getLastSyncHistoryMs(),
          equals(PreferencesService.defaultLastSyncMs),
        );
        expect(await service.getLastSyncHistory(), isNull);
      },
    );

    test('persiste y recupera todas las preferencias configuradas', () async {
      final syncAppt = DateTime(2026, 11, 20, 14, 30);
      final syncHist = DateTime(2026, 11, 20, 15, 45);

      await service.setLastLoginEmail('paciente@vitalis.com');
      await service.setOnboardingSeen(true);
      await service.setPreferredThemeMode('dark');
      await service.setLastSyncAppointments(syncAppt);
      await service.setLastSyncHistory(syncHist);

      expect(await service.getLastLoginEmail(), equals('paciente@vitalis.com'));
      expect(await service.getOnboardingSeen(), isTrue);
      expect(await service.getPreferredThemeMode(), equals('dark'));
      expect(await service.getLastSyncAppointments(), equals(syncAppt));
      expect(await service.getLastSyncHistory(), equals(syncHist));
    });

    test('clear() elimina solo las claves propias usando allowList', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            PreferencesService.keyLastLoginEmail: 'doctor@vitalis.com',
            PreferencesService.keyOnboardingSeen: true,
            'external_sdk_key': 'keep-me',
          });
      service = PreferencesService();

      await service.clear();

      expect(await service.getLastLoginEmail(), equals(''));
      expect(await service.getOnboardingSeen(), isFalse);

      final rawPrefs = SharedPreferencesAsync();
      expect(await rawPrefs.getString('external_sdk_key'), equals('keep-me'));
    });
  });
}
