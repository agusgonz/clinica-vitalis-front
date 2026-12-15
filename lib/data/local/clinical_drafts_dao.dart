import 'dao_support.dart';
import 'database_helper.dart';

/// Persistence record representing a draft row in `clinical_drafts`.
class CachedClinicalDraftRecord {
  const CachedClinicalDraftRecord({
    required this.draftKey,
    required this.appointmentId,
    required this.patientId,
    required this.systolicPressure,
    required this.diastolicPressure,
    required this.weight,
    required this.temperature,
    required this.isSynced,
    required this.updatedAt,
    required this.encryptedPayload,
  });

  final String draftKey;
  final String appointmentId;
  final String patientId;
  final int systolicPressure;
  final int diastolicPressure;
  final double weight;
  final double temperature;
  final bool isSynced;
  final DateTime updatedAt;
  final String encryptedPayload;

  /// Serializes this draft into a SQLite-compatible column map.
  Map<String, Object?> toMap() => {
    'draft_key': draftKey,
    'appointment_id': appointmentId,
    'patient_id': patientId,
    'systolic_pressure': systolicPressure,
    'diastolic_pressure': diastolicPressure,
    'weight': weight,
    'temperature': temperature,
    'is_synced': isSynced ? 1 : 0,
    'updated_at': updatedAt.millisecondsSinceEpoch,
    'encrypted_payload': encryptedPayload,
  };

  /// Reconstructs a [CachedClinicalDraftRecord] from a SQLite row map.
  ///
  /// Casts numeric REAL columns through `(row[...] as num).toDouble()` to avoid
  /// SQLite `int` vs `double` coercion exceptions on whole numbers.
  factory CachedClinicalDraftRecord.fromMap(Map<String, Object?> row) {
    return CachedClinicalDraftRecord(
      draftKey: row['draft_key'] as String,
      appointmentId: row['appointment_id'] as String,
      patientId: row['patient_id'] as String,
      systolicPressure: row['systolic_pressure'] as int,
      diastolicPressure: row['diastolic_pressure'] as int,
      weight: (row['weight'] as num).toDouble(),
      temperature: (row['temperature'] as num).toDouble(),
      isSynced: (row['is_synced'] as int? ?? 0) == 1,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
      encryptedPayload: row['encrypted_payload'] as String,
    );
  }
}

/// Data Access Object for the `clinical_drafts` table.
///
/// All SQL queries use `?` placeholders and `whereArgs`.
class ClinicalDraftsDao with SqliteDaoSupport {
  ClinicalDraftsDao(this._dbHelper);

  final DatabaseHelper _dbHelper;

  @override
  DatabaseHelper get dbHelper => _dbHelper;

  @override
  String get tableName => DatabaseHelper.tableClinicalDrafts;

  @override
  String get primaryKeyColumn => 'draft_key';

  /// Inserts or replaces a single clinical draft record.
  Future<void> upsert(CachedClinicalDraftRecord record) =>
      upsertRow(record.toMap());

  /// Returns the draft matching [draftKey], or `null` if not found.
  Future<CachedClinicalDraftRecord?> getByKey(String draftKey) async {
    final rows = await queryRows(
      where: 'draft_key = ?',
      whereArgs: [draftKey],
      webFilter: (row) => row['draft_key'] == draftKey,
    );
    if (rows.isEmpty) {
      return null;
    }
    return CachedClinicalDraftRecord.fromMap(rows.first);
  }

  /// Returns the draft associated with [appointmentId], or `null` if absent.
  Future<CachedClinicalDraftRecord?> getByAppointmentId(
    String appointmentId,
  ) async {
    final rows = await queryRows(
      where: 'appointment_id = ?',
      whereArgs: [appointmentId],
      orderBy: 'updated_at DESC',
      webFilter: (row) => row['appointment_id'] == appointmentId,
    );
    if (rows.isEmpty) {
      return null;
    }
    return CachedClinicalDraftRecord.fromMap(rows.first);
  }

  /// Lists all drafts awaiting synchronization (`is_synced = 0`).
  Future<List<CachedClinicalDraftRecord>> getPendingUnsynced() async {
    final rows = await queryRows(
      where: 'is_synced = ?',
      whereArgs: [0],
      orderBy: 'updated_at ASC',
      webFilter: (row) => (row['is_synced'] as int? ?? 0) == 0,
    );
    return rows.map(CachedClinicalDraftRecord.fromMap).toList();
  }

  /// Returns all stored clinical drafts.
  Future<List<CachedClinicalDraftRecord>> getAll() async {
    final rows = await queryRows(orderBy: 'updated_at DESC');
    return rows.map(CachedClinicalDraftRecord.fromMap).toList();
  }

  /// Marks the draft identified by [draftKey] as synced or unsynced.
  Future<int> markSynced(String draftKey, {required bool synced}) async {
    final db = await dbHelper.database;
    final syncedInt = synced ? 1 : 0;
    if (db == null) {
      final existing = dbHelper.webFallbackStore.findByKey(tableName, draftKey);
      if (existing == null) {
        return 0;
      }
      existing['is_synced'] = syncedInt;
      dbHelper.webFallbackStore.upsert(tableName, draftKey, existing);
      return 1;
    }
    return db.update(
      tableName,
      {'is_synced': syncedInt},
      where: 'draft_key = ?',
      whereArgs: [draftKey],
    );
  }

  /// Deletes the draft with [draftKey].
  Future<int> deleteByKey(String draftKey) => deleteByPrimaryKey(draftKey);

  /// Clears all clinical draft rows.
  Future<void> clear() => clearTable();
}
