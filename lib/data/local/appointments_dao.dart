import 'dao_support.dart';
import 'database_helper.dart';

/// Persistence record representing a cached row in `appointments_cache`.
class CachedAppointmentRecord {
  const CachedAppointmentRecord({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.doctorName,
    required this.branch,
    required this.dateTime,
    required this.status,
    required this.isUpcoming,
    required this.updatedAt,
    required this.encryptedPayload,
    this.scheduledAt,
  });

  final String id;
  final String patientId;
  final String doctorId;
  final String doctorName;
  final String branch;
  final String dateTime;
  final String status;
  final bool isUpcoming;
  final DateTime? scheduledAt;
  final DateTime updatedAt;
  final String encryptedPayload;

  /// Serializes this record into a SQLite-compatible column map.
  Map<String, Object?> toMap() => {
    'id': id,
    'patient_id': patientId,
    'doctor_id': doctorId,
    'doctor_name': doctorName,
    'branch': branch,
    'date_time': dateTime,
    'status': status,
    'is_upcoming': isUpcoming ? 1 : 0,
    'scheduled_at_ms': scheduledAt?.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
    'encrypted_payload': encryptedPayload,
  };

  /// Reconstructs a [CachedAppointmentRecord] from a SQLite row map.
  factory CachedAppointmentRecord.fromMap(Map<String, Object?> row) {
    final scheduledMs = row['scheduled_at_ms'] as int?;
    return CachedAppointmentRecord(
      id: row['id'] as String,
      patientId: row['patient_id'] as String,
      doctorId: row['doctor_id'] as String,
      doctorName: row['doctor_name'] as String,
      branch: row['branch'] as String,
      dateTime: row['date_time'] as String,
      status: row['status'] as String,
      isUpcoming: (row['is_upcoming'] as int? ?? 0) == 1,
      scheduledAt: scheduledMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(scheduledMs),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
      encryptedPayload: row['encrypted_payload'] as String,
    );
  }
}

/// Data Access Object for the `appointments_cache` table.
///
/// All SQL filters use parameterized `?` placeholders and `whereArgs`.
class AppointmentsDao with SqliteDaoSupport {
  AppointmentsDao(this._dbHelper);

  final DatabaseHelper _dbHelper;

  @override
  DatabaseHelper get dbHelper => _dbHelper;

  @override
  String get tableName => DatabaseHelper.tableAppointments;

  @override
  String get primaryKeyColumn => 'id';

  /// Inserts or updates a batch of cached appointments.
  Future<void> upsertAll(List<CachedAppointmentRecord> records) =>
      upsertRows(records.map((r) => r.toMap()).toList());

  /// Atomically replaces all cached appointments with [records].
  Future<void> replaceAll(List<CachedAppointmentRecord> records) =>
      replaceRows(records.map((r) => r.toMap()).toList());

  /// Returns all cached appointments ordered by most recent update.
  Future<List<CachedAppointmentRecord>> getAll() async {
    final rows = await queryRows(orderBy: 'updated_at DESC');
    return rows.map(CachedAppointmentRecord.fromMap).toList();
  }

  /// Looks up a cached appointment by [id] using a parameterized query.
  Future<CachedAppointmentRecord?> getById(String id) async {
    final rows = await queryRows(
      where: 'id = ?',
      whereArgs: [id],
      webFilter: (row) => row['id'] == id,
    );
    if (rows.isEmpty) {
      return null;
    }
    return CachedAppointmentRecord.fromMap(rows.first);
  }

  /// Queries cached appointments filtered by [patientId] and optional [onlyUpcoming].
  Future<List<CachedAppointmentRecord>> getByPatientId(
    String patientId, {
    bool? onlyUpcoming,
  }) async {
    final upcomingInt = onlyUpcoming == null ? null : (onlyUpcoming ? 1 : 0);
    final rows = await queryRows(
      where: upcomingInt == null
          ? 'patient_id = ?'
          : 'patient_id = ? AND is_upcoming = ?',
      whereArgs: upcomingInt == null ? [patientId] : [patientId, upcomingInt],
      orderBy: 'updated_at DESC',
      webFilter: (row) =>
          row['patient_id'] == patientId &&
          (upcomingInt == null || row['is_upcoming'] == upcomingInt),
    );
    return rows.map(CachedAppointmentRecord.fromMap).toList();
  }

  /// Queries cached appointments matching [status] using a parameterized query.
  Future<List<CachedAppointmentRecord>> getByStatus(String status) async {
    final rows = await queryRows(
      where: 'status = ?',
      whereArgs: [status],
      orderBy: 'updated_at DESC',
      webFilter: (row) => row['status'] == status,
    );
    return rows.map(CachedAppointmentRecord.fromMap).toList();
  }

  /// Deletes the appointment with [id].
  Future<int> deleteById(String id) => deleteByPrimaryKey(id);

  /// Clears every cached appointment row.
  Future<void> clear() => clearTable();
}
