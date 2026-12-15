import 'dao_support.dart';
import 'database_helper.dart';

/// Persistence record representing a cached row in `medical_documents_cache`.
class CachedMedicalDocumentRecord {
  const CachedMedicalDocumentRecord({
    required this.id,
    required this.patientId,
    required this.docType,
    required this.title,
    required this.documentDate,
    required this.isCritical,
    required this.updatedAt,
    required this.encryptedPayload,
  });

  final String id;
  final String patientId;
  final String docType;
  final String title;
  final String documentDate;
  final bool isCritical;
  final DateTime updatedAt;
  final String encryptedPayload;

  /// Serializes this record into a SQLite-compatible column map.
  Map<String, Object?> toMap() => {
    'id': id,
    'patient_id': patientId,
    'doc_type': docType,
    'title': title,
    'document_date': documentDate,
    'is_critical': isCritical ? 1 : 0,
    'updated_at': updatedAt.millisecondsSinceEpoch,
    'encrypted_payload': encryptedPayload,
  };

  /// Reconstructs a [CachedMedicalDocumentRecord] from a SQLite row map.
  factory CachedMedicalDocumentRecord.fromMap(Map<String, Object?> row) {
    return CachedMedicalDocumentRecord(
      id: row['id'] as String,
      patientId: row['patient_id'] as String,
      docType: row['doc_type'] as String,
      title: row['title'] as String,
      documentDate: row['document_date'] as String,
      isCritical: (row['is_critical'] as int? ?? 0) == 1,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
      encryptedPayload: row['encrypted_payload'] as String,
    );
  }
}

/// Data Access Object for the `medical_documents_cache` table.
///
/// All SQL queries use `?` placeholders and `whereArgs`.
class MedicalDocumentsDao with SqliteDaoSupport {
  MedicalDocumentsDao(this._dbHelper);

  final DatabaseHelper _dbHelper;

  @override
  DatabaseHelper get dbHelper => _dbHelper;

  @override
  String get tableName => DatabaseHelper.tableMedicalDocuments;

  @override
  String get primaryKeyColumn => 'id';

  /// Inserts or updates a list of cached medical documents.
  Future<void> upsertAll(List<CachedMedicalDocumentRecord> records) =>
      upsertRows(records.map((r) => r.toMap()).toList());

  /// Atomically replaces all cached medical documents with [records].
  Future<void> replaceAll(List<CachedMedicalDocumentRecord> records) =>
      replaceRows(records.map((r) => r.toMap()).toList());

  /// Returns all cached medical documents.
  Future<List<CachedMedicalDocumentRecord>> getAll() async {
    final rows = await queryRows(orderBy: 'updated_at DESC');
    return rows.map(CachedMedicalDocumentRecord.fromMap).toList();
  }

  /// Finds a cached document by [id] using a parameterized query.
  Future<CachedMedicalDocumentRecord?> getById(String id) async {
    final rows = await queryRows(
      where: 'id = ?',
      whereArgs: [id],
      webFilter: (row) => row['id'] == id,
    );
    if (rows.isEmpty) {
      return null;
    }
    return CachedMedicalDocumentRecord.fromMap(rows.first);
  }

  /// Queries documents by [docType] (e.g. `prescription`, `report`, `labTest`).
  Future<List<CachedMedicalDocumentRecord>> getByType(String docType) async {
    final rows = await queryRows(
      where: 'doc_type = ?',
      whereArgs: [docType],
      orderBy: 'updated_at DESC',
      webFilter: (row) => row['doc_type'] == docType,
    );
    return rows.map(CachedMedicalDocumentRecord.fromMap).toList();
  }

  /// Queries documents belonging to [patientId].
  Future<List<CachedMedicalDocumentRecord>> getByPatientId(
    String patientId,
  ) async {
    final rows = await queryRows(
      where: 'patient_id = ?',
      whereArgs: [patientId],
      orderBy: 'updated_at DESC',
      webFilter: (row) => row['patient_id'] == patientId,
    );
    return rows.map(CachedMedicalDocumentRecord.fromMap).toList();
  }

  /// Deletes a cached document by [id].
  Future<int> deleteById(String id) => deleteByPrimaryKey(id);

  /// Clears all rows in `medical_documents_cache`.
  Future<void> clear() => clearTable();
}
