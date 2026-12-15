import 'package:clinica_vitalis_app/data/local/database_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('DatabaseHelper (SQLite Multiplataforma)', () {
    test(
      'crea las 4 tablas del esquema v1 en base de datos en memoria',
      () async {
        final helper = DatabaseHelper(
          factory: databaseFactoryFfi,
          databaseName: inMemoryDatabasePath,
          singleInstance: false,
          isWebOverride: false,
        );

        final db = await helper.database;
        expect(db, isNotNull);
        expect(db!.isOpen, isTrue);

        final tablesResult = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        );
        final tableNames = tablesResult
            .map((row) => row['name'] as String)
            .toSet();

        expect(tableNames, containsAll(DatabaseHelper.allTables));

        final userVersionRows = await db.rawQuery('PRAGMA user_version');
        expect(userVersionRows.first['user_version'], equals(1));

        await helper.close();
      },
    );

    test(
      'resolveFactory selecciona FFI en escritorio y null en Web (kIsWeb)',
      () {
        final desktopHelper = DatabaseHelper(
          isWebOverride: false,
          platformOverride: TargetPlatform.windows,
        );
        expect(desktopHelper.usesInMemoryFallback, isFalse);
        expect(desktopHelper.resolveFactory(), equals(databaseFactoryFfi));

        final webHelper = DatabaseHelper(isWebOverride: true);
        expect(webHelper.usesInMemoryFallback, isTrue);
        expect(webHelper.resolveFactory(), isNull);
      },
    );

    test(
      'en Web (kIsWeb) usa WebInMemoryTableStore sin abrir SQLite',
      () async {
        final webHelper = DatabaseHelper(isWebOverride: true);

        expect(await webHelper.database, isNull);
        webHelper.webFallbackStore.upsert(
          DatabaseHelper.tableNotifications,
          'notif_1',
          {'id': 'notif_1', 'title': 'Recordatorio', 'is_read': 0},
        );

        expect(
          webHelper.webFallbackStore.queryAll(
            DatabaseHelper.tableNotifications,
          ),
          hasLength(1),
        );

        await webHelper.clearAllTables();
        expect(
          webHelper.webFallbackStore.queryAll(
            DatabaseHelper.tableNotifications,
          ),
          isEmpty,
        );
      },
    );

    test(
      'clearAllTables vacía todas las tablas SQLite en una transacción',
      () async {
        final helper = DatabaseHelper(
          factory: databaseFactoryFfi,
          databaseName: inMemoryDatabasePath,
          singleInstance: false,
          isWebOverride: false,
        );
        final db = (await helper.database)!;

        await db.insert(DatabaseHelper.tableNotifications, {
          'id': 'n1',
          'title': 'Aviso',
          'message': 'Contenido',
          'date_label': 'Hoy',
          'type': 'general',
          'is_read': 0,
          'received_at': DateTime.now().millisecondsSinceEpoch,
        });

        expect(await db.query(DatabaseHelper.tableNotifications), hasLength(1));

        await helper.clearAllTables();
        expect(await db.query(DatabaseHelper.tableNotifications), isEmpty);

        await helper.close();
      },
    );
  });
}
