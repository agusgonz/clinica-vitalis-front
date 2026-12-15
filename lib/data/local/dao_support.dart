import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'database_helper.dart';

/// Shared helper operations for SQLite DAOs with clean Web in-memory fallback.
///
/// Every SQLite query uses parameterized `where` clauses and `whereArgs`.
mixin SqliteDaoSupport {
  /// Target [DatabaseHelper] owning the SQLite / Web fallback store.
  DatabaseHelper get dbHelper;

  /// SQLite table managed by this DAO.
  String get tableName;

  /// Primary key column name for this table.
  String get primaryKeyColumn;

  /// Inserts or replaces a single mapped row.
  Future<void> upsertRow(Map<String, Object?> row) async {
    final db = await dbHelper.database;
    if (db == null) {
      dbHelper.webFallbackStore.upsert(
        tableName,
        row[primaryKeyColumn].toString(),
        row,
      );
      return;
    }
    await db.insert(
      tableName,
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Inserts or replaces a batch of mapped rows inside a transaction.
  Future<void> upsertRows(List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) {
      return;
    }
    final db = await dbHelper.database;
    if (db == null) {
      for (final row in rows) {
        dbHelper.webFallbackStore.upsert(
          tableName,
          row[primaryKeyColumn].toString(),
          row,
        );
      }
      return;
    }
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          tableName,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Atomically clears [tableName] and inserts [rows] in a single transaction.
  Future<void> replaceRows(List<Map<String, Object?>> rows) async {
    final db = await dbHelper.database;
    if (db == null) {
      dbHelper.webFallbackStore.clearTable(tableName);
      for (final row in rows) {
        dbHelper.webFallbackStore.upsert(
          tableName,
          row[primaryKeyColumn].toString(),
          row,
        );
      }
      return;
    }
    await db.transaction((txn) async {
      await txn.delete(tableName);
      if (rows.isEmpty) {
        return;
      }
      final batch = txn.batch();
      for (final row in rows) {
        batch.insert(
          tableName,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Executes a parameterized SQLite `SELECT` query, or filters the Web fallback store.
  Future<List<Map<String, Object?>>> queryRows({
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
    bool Function(Map<String, Object?> row)? webFilter,
  }) async {
    final db = await dbHelper.database;
    if (db == null) {
      final all = dbHelper.webFallbackStore.queryAll(tableName);
      if (webFilter == null) {
        return all;
      }
      return all.where(webFilter).toList();
    }
    return db.query(
      tableName,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );
  }

  /// Deletes rows matching a parameterized `where` / `whereArgs` predicate.
  Future<int> deleteByPrimaryKey(String id) async {
    final db = await dbHelper.database;
    if (db == null) {
      final existed =
          dbHelper.webFallbackStore.findByKey(tableName, id) != null;
      dbHelper.webFallbackStore.deleteByKey(tableName, id);
      return existed ? 1 : 0;
    }
    return db.delete(
      tableName,
      where: '$primaryKeyColumn = ?',
      whereArgs: [id],
    );
  }

  /// Removes all rows from [tableName].
  Future<void> clearTable() async {
    final db = await dbHelper.database;
    if (db == null) {
      dbHelper.webFallbackStore.clearTable(tableName);
      return;
    }
    await db.delete(tableName);
  }
}
