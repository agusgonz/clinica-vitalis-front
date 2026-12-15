import '../../domain/models/app_notification.dart';
import 'dao_support.dart';
import 'database_helper.dart';

/// Persistence record representing a cached row in `notifications_inbox`.
class CachedNotificationRecord {
  const CachedNotificationRecord({
    required this.id,
    required this.title,
    required this.message,
    required this.dateLabel,
    required this.type,
    required this.isRead,
    required this.receivedAt,
  });

  final String id;
  final String title;
  final String message;
  final String dateLabel;
  final String type;
  final bool isRead;
  final DateTime receivedAt;

  /// Creates a persistence record from an [AppNotification] domain entity.
  factory CachedNotificationRecord.fromDomain(
    AppNotification notification, {
    DateTime? receivedAt,
  }) {
    return CachedNotificationRecord(
      id: notification.id,
      title: notification.title,
      message: notification.message,
      dateLabel: notification.date,
      type: notification.type.name,
      isRead: notification.isRead,
      receivedAt: receivedAt ?? DateTime.now(),
    );
  }

  /// Maps this cached row back to an [AppNotification] domain entity.
  AppNotification toDomain() {
    final parsedType = NotificationType.values.firstWhere(
      (t) => t.name == type,
      orElse: () => NotificationType.general,
    );
    return AppNotification(
      id: id,
      title: title,
      message: message,
      date: dateLabel,
      isRead: isRead,
      type: parsedType,
    );
  }

  /// Serializes this record into a SQLite-compatible column map.
  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'message': message,
    'date_label': dateLabel,
    'type': type,
    'is_read': isRead ? 1 : 0,
    'received_at': receivedAt.millisecondsSinceEpoch,
  };

  /// Reconstructs a [CachedNotificationRecord] from a SQLite row map.
  factory CachedNotificationRecord.fromMap(Map<String, Object?> row) {
    return CachedNotificationRecord(
      id: row['id'] as String,
      title: row['title'] as String,
      message: row['message'] as String,
      dateLabel: row['date_label'] as String,
      type: row['type'] as String,
      isRead: (row['is_read'] as int? ?? 0) == 1,
      receivedAt: DateTime.fromMillisecondsSinceEpoch(
        row['received_at'] as int,
      ),
    );
  }
}

/// Data Access Object for the `notifications_inbox` table.
///
/// All SQL queries use `?` placeholders and `whereArgs`.
class NotificationsDao with SqliteDaoSupport {
  NotificationsDao(this._dbHelper);

  final DatabaseHelper _dbHelper;

  @override
  DatabaseHelper get dbHelper => _dbHelper;

  @override
  String get tableName => DatabaseHelper.tableNotifications;

  @override
  String get primaryKeyColumn => 'id';

  /// Inserts or replaces a list of notification records.
  Future<void> upsertAll(List<CachedNotificationRecord> records) =>
      upsertRows(records.map((r) => r.toMap()).toList());

  /// Atomically replaces all cached notifications with [records].
  Future<void> replaceAll(List<CachedNotificationRecord> records) =>
      replaceRows(records.map((r) => r.toMap()).toList());

  /// Returns all cached notifications ordered by reception time descending.
  Future<List<CachedNotificationRecord>> getAll() async {
    final rows = await queryRows(orderBy: 'received_at DESC');
    return rows.map(CachedNotificationRecord.fromMap).toList();
  }

  /// Finds a notification by [id] using a parameterized query.
  Future<CachedNotificationRecord?> getById(String id) async {
    final rows = await queryRows(
      where: 'id = ?',
      whereArgs: [id],
      webFilter: (row) => row['id'] == id,
    );
    if (rows.isEmpty) {
      return null;
    }
    return CachedNotificationRecord.fromMap(rows.first);
  }

  /// Returns only unread notifications (`is_read = 0`).
  Future<List<CachedNotificationRecord>> getUnread() async {
    final rows = await queryRows(
      where: 'is_read = ?',
      whereArgs: [0],
      orderBy: 'received_at DESC',
      webFilter: (row) => (row['is_read'] as int? ?? 0) == 0,
    );
    return rows.map(CachedNotificationRecord.fromMap).toList();
  }

  /// Marks notification [id] as read (`is_read = 1`) via parameterized update.
  Future<int> markAsRead(String id) async {
    final db = await dbHelper.database;
    if (db == null) {
      final existing = dbHelper.webFallbackStore.findByKey(tableName, id);
      if (existing == null) {
        return 0;
      }
      existing['is_read'] = 1;
      dbHelper.webFallbackStore.upsert(tableName, id, existing);
      return 1;
    }
    return db.update(
      tableName,
      {'is_read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a notification row by [id].
  Future<int> deleteById(String id) => deleteByPrimaryKey(id);

  /// Clears all rows in `notifications_inbox`.
  Future<void> clear() => clearTable();
}
