import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Clean in-memory fallback store used when running in a browser (`kIsWeb`).
class WebInMemoryTableStore {
  final Map<String, Map<String, Map<String, Object?>>> _tables = {};

  Map<String, Map<String, Object?>> _table(String tableName) =>
      _tables.putIfAbsent(tableName, () => <String, Map<String, Object?>>{});

  /// Inserts or replaces a [row] identified by [key] in [tableName].
  void upsert(String tableName, String key, Map<String, Object?> row) {
    _table(tableName)[key] = Map<String, Object?>.from(row);
  }

  /// Returns shallow copies of all rows stored in [tableName].
  List<Map<String, Object?>> queryAll(String tableName) {
    return _table(tableName).values
        .map((row) => Map<String, Object?>.from(row))
        .toList();
  }

  /// Finds a single row by primary [key] in [tableName], or `null` if absent.
  Map<String, Object?>? findByKey(String tableName, String key) {
    final row = _table(tableName)[key];
    return row == null ? null : Map<String, Object?>.from(row);
  }

  /// Deletes a single row by [key] from [tableName].
  void deleteByKey(String tableName, String key) {
    _table(tableName).remove(key);
  }

  /// Clears all rows in [tableName].
  void clearTable(String tableName) {
    _table(tableName).clear();
  }

  /// Clears all cached tables in memory.
  void clearAll() {
    for (final table in _tables.values) {
      table.clear();
    }
  }
}

/// Cross-platform SQLite infrastructure helper (Android, Windows/Linux FFI,
/// tests in-memory, and clean browser fallback on Web).
class DatabaseHelper {
  /// Creates a [DatabaseHelper].
  ///
  /// Inject [factory] explicitly for tests (`databaseFactoryFfi` +
  /// `inMemoryDatabasePath` + `singleInstance: false`) or custom database setups.
  DatabaseHelper({
    DatabaseFactory? factory,
    String databaseName = defaultDatabaseName,
    bool singleInstance = true,
    bool? isWebOverride,
    TargetPlatform? platformOverride,
  }) : _injectedFactory = factory,
       _databaseName = databaseName,
       _singleInstance = singleInstance,
       _isWeb = isWebOverride ?? kIsWeb,
       _platform = platformOverride ?? defaultTargetPlatform;

  /// Current SQLite schema version.
  static const int databaseVersion = 1;

  /// Default on-disk database filename.
  static const String defaultDatabaseName = 'vitalis_cache.db';

  /// Table storing offline-cached appointments.
  static const String tableAppointments = 'appointments_cache';

  /// Table storing offline-cached medical documents and prescriptions.
  static const String tableMedicalDocuments = 'medical_documents_cache';

  /// Table storing clinical encounter drafts (vitals & encrypted SOAP payloads).
  static const String tableClinicalDrafts = 'clinical_drafts';

  /// Table storing cached inbox notifications.
  static const String tableNotifications = 'notifications_inbox';

  /// Ordered list of all cache tables managed by schema v1.
  static const List<String> allTables = [
    tableAppointments,
    tableMedicalDocuments,
    tableClinicalDrafts,
    tableNotifications,
  ];

  final DatabaseFactory? _injectedFactory;
  final String _databaseName;
  final bool _singleInstance;
  final bool _isWeb;
  final TargetPlatform _platform;

  final WebInMemoryTableStore _webFallbackStore = WebInMemoryTableStore();

  Database? _database;
  Future<Database>? _openingFuture;

  /// Whether this helper uses the clean in-memory Web fallback (`kIsWeb`).
  bool get usesInMemoryFallback => _isWeb;

  /// In-memory table store active when [usesInMemoryFallback] is `true`.
  WebInMemoryTableStore get webFallbackStore => _webFallbackStore;

  /// Resolves the [DatabaseFactory] appropriate for the active platform.
  ///
  /// Returns `null` when [usesInMemoryFallback] is `true`.
  DatabaseFactory? resolveFactory() {
    if (_isWeb) {
      return null;
    }
    if (_injectedFactory != null) {
      return _injectedFactory;
    }
    if (_platform == TargetPlatform.windows ||
        _platform == TargetPlatform.linux ||
        _platform == TargetPlatform.macOS) {
      sqfliteFfiInit();
      return databaseFactoryFfi;
    }
    return sqflite.databaseFactory;
  }

  /// Lazily opens and returns the SQLite [Database], or `null` on Web fallback.
  Future<Database?> get database async {
    if (_isWeb) {
      return null;
    }
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    final pending = _openingFuture;
    if (pending != null) {
      return pending;
    }

    final future = _openDatabase();
    _openingFuture = future;
    try {
      final db = await future;
      _database = db;
      return db;
    } finally {
      _openingFuture = null;
    }
  }

  Future<Database> _openDatabase() async {
    final factory = resolveFactory()!;
    final dbPath = _databaseName == sqflite.inMemoryDatabasePath
        ? sqflite.inMemoryDatabasePath
        : join(await factory.getDatabasesPath(), _databaseName);

    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: databaseVersion,
        singleInstance: _singleInstance,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      await txn.execute('''
        CREATE TABLE $tableAppointments (
          id TEXT PRIMARY KEY,
          patient_id TEXT NOT NULL,
          doctor_id TEXT NOT NULL,
          doctor_name TEXT NOT NULL,
          branch TEXT NOT NULL,
          date_time TEXT NOT NULL,
          status TEXT NOT NULL,
          is_upcoming INTEGER NOT NULL DEFAULT 1,
          scheduled_at_ms INTEGER,
          updated_at INTEGER NOT NULL,
          encrypted_payload TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE INDEX idx_appointments_patient_upcoming
        ON $tableAppointments (patient_id, is_upcoming)
      ''');

      await txn.execute('''
        CREATE TABLE $tableMedicalDocuments (
          id TEXT PRIMARY KEY,
          patient_id TEXT NOT NULL,
          doc_type TEXT NOT NULL,
          title TEXT NOT NULL,
          document_date TEXT NOT NULL,
          is_critical INTEGER NOT NULL DEFAULT 0,
          updated_at INTEGER NOT NULL,
          encrypted_payload TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE INDEX idx_medical_documents_type
        ON $tableMedicalDocuments (doc_type)
      ''');

      await txn.execute('''
        CREATE TABLE $tableClinicalDrafts (
          draft_key TEXT PRIMARY KEY,
          appointment_id TEXT NOT NULL,
          patient_id TEXT NOT NULL,
          systolic_pressure INTEGER NOT NULL,
          diastolic_pressure INTEGER NOT NULL,
          weight REAL NOT NULL,
          temperature REAL NOT NULL,
          is_synced INTEGER NOT NULL DEFAULT 0,
          updated_at INTEGER NOT NULL,
          encrypted_payload TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE $tableNotifications (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          message TEXT NOT NULL,
          date_label TEXT NOT NULL,
          type TEXT NOT NULL,
          is_read INTEGER NOT NULL DEFAULT 0,
          received_at INTEGER NOT NULL
        )
      ''');
    });
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Version 1 initial schema; future migrations go here cleanly.
  }

  /// Deletes all rows across all offline cache tables (e.g. during logout).
  Future<void> clearAllTables() async {
    _webFallbackStore.clearAll();
    final db = await database;
    if (db == null) {
      return;
    }
    await db.transaction((txn) async {
      for (final table in allTables) {
        await txn.delete(table);
      }
    });
  }

  /// Closes the active database connection if open.
  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
