import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/character.dart';

class DatabaseHelper {
  static const _databaseName = 'seal_characters.db';
  static const _databaseVersion = 2;

  DatabaseHelper._();
  static final instance = DatabaseHelper._();

  Database? _database;
  String? _dbPath;

  Future<String> get dbPath async {
    _dbPath ??= p.join(
      (await getApplicationDocumentsDirectory()).path,
      _databaseName,
    );
    return _dbPath!;
  }

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final path = await dbPath;

    if (!await File(path).exists()) {
      await _copyFromAssets(path);
    }

    final db = await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );

    return db;
  }

  Future<void> _copyFromAssets(String targetPath) async {
    try {
      final data = await rootBundle.load('assets/db/$_databaseName');
      final bytes = data.buffer.asUint8List();
      await File(targetPath).writeAsBytes(bytes);
    } catch (_) {
      // Database not found in assets; create empty.
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS characters (
        id          INTEGER PRIMARY KEY,
        char_text   TEXT    NOT NULL UNIQUE,
        image_path  TEXT    NOT NULL,
        simplified  TEXT    NOT NULL DEFAULT '',
        traditional TEXT    NOT NULL DEFAULT '',
        variants    TEXT    DEFAULT '[]',
        description TEXT    DEFAULT '',
        style       TEXT    DEFAULT 'default'
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_char_text ON characters(char_text)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_simplified ON characters(simplified)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_traditional ON characters(traditional)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // The bundled database already has the correct schema.
    // No migration needed — future schema changes will be handled here.
  }

  /// Backs up the current database file to [backupPath].
  /// Caller must ensure the database is closed first.
  Future<void> backup(String backupPath) async {
    final path = await dbPath;
    final dbFile = File(path);
    if (await dbFile.exists()) {
      await dbFile.copy(backupPath);
    }
  }

  /// Replaces the database file from [sourceFile] and reopens the database.
  /// The database must be closed before calling this.
  Future<void> replaceDatabase(File sourceFile) async {
    final path = await dbPath;
    final target = File(path);
    final dir = target.parent;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    await sourceFile.copy(path);
    _database = null;
  }

  /// Restores the database from a backup file created during import.
  /// The database must be closed before calling this.
  Future<void> restoreFromBackup(String backupPath) async {
    final path = await dbPath;
    final backup = File(backupPath);
    if (await backup.exists()) {
      await backup.copy(path);
    }
  }

  /// Closes the database connection and resets internal state.
  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<({List<Character> found, List<String> missing})> lookupCharacters(
    List<String> chars,
  ) async {
    final db = await database;
    final found = <Character>[];
    final foundSet = <String>{};
    final missing = <String>[];

    final placeholders = chars.map((_) => '?').join(',');
    final rows = await db.rawQuery(
      'SELECT * FROM characters WHERE char_text IN ($placeholders)',
      chars,
    );

    for (final row in rows) {
      final ch = Character.fromMap(row);
      found.add(ch);
      foundSet.add(ch.charText);
    }

    for (final char in chars) {
      if (!foundSet.contains(char)) {
        missing.add(char);
      }
    }

    return (found: found, missing: missing);
  }

  Future<Character?> lookupCharacter(String char) async {
    final result = await lookupCharacters([char]);
    return result.found.isNotEmpty ? result.found.first : null;
  }

  Future<Map<String, List<Character>>> fuzzyLookupCharacters(
    List<String> chars,
  ) async {
    if (chars.isEmpty) return {};

    final db = await database;
    final groups = <String>[];
    final params = <String>[];
    for (final char in chars) {
      groups.add(
          '(char_text = ? OR simplified = ? OR traditional = ? OR variants LIKE ?)');
      params.addAll([char, char, char, '%"$char"%']);
    }
    final sql = 'SELECT * FROM characters WHERE ${groups.join(' OR ')}';
    final rows = await db.rawQuery(sql, params);

    final records = <String, List<Character>>{};
    for (final char in chars) {
      records[char] = [];
    }

    for (final row in rows) {
      final ch = Character.fromMap(row);
      for (final char in chars) {
        if (ch.matchPriority(char) >= 0) {
          records[char]!.add(ch);
        }
      }
    }

    records.removeWhere((_, list) => list.isEmpty);
    return records;
  }

  Future<int> updateCharacter(Character ch) async {
    final db = await database;
    return db.update(
      'characters',
      {
        'simplified': ch.simplified,
        'traditional': ch.traditional,
        'variants': jsonEncode(ch.variants),
        'description': ch.description,
      },
      where: 'id = ?',
      whereArgs: [ch.id],
    );
  }

  Future<List<Character>> searchCharacters(
    String query, {
    int limit = 100,
    int offset = 0,
  }) async {
    if (query.isEmpty) {
      return getAllCharactersPaginated(limit: limit, offset: offset);
    }
    final db = await database;
    final pattern = '%$query%';
    final rows = await db.rawQuery(
      '''SELECT * FROM characters
         WHERE char_text LIKE ? OR simplified LIKE ? OR traditional LIKE ?
            OR variants LIKE ?
         ORDER BY char_text
         LIMIT ? OFFSET ?''',
      [pattern, pattern, pattern, pattern, limit, offset],
    );
    return rows.map(Character.fromMap).toList();
  }

  Future<List<Character>> getAllCharactersPaginated({
    int limit = 100,
    int offset = 0,
  }) async {
    final db = await database;
    final rows = await db.query(
      'characters',
      orderBy: 'char_text',
      limit: limit,
      offset: offset,
    );
    return rows.map(Character.fromMap).toList();
  }

  Future<List<Character>> getAllCharacters() async {
    final db = await database;
    final rows = await db.query('characters', orderBy: 'char_text');
    return rows.map(Character.fromMap).toList();
  }

  Future<int> insertCharacter({
    required String charText,
    required String imagePath,
    String simplified = '',
    String traditional = '',
    String variants = '[]',
    String description = '',
    String style = 'default',
  }) async {
    final db = await database;
    return db.insert('characters', {
      'char_text': charText,
      'image_path': imagePath,
      'simplified': simplified,
      'traditional': traditional,
      'variants': variants,
      'description': description,
      'style': style,
    });
  }

  Future<int> getCharacterCount() async {
    final db = await database;
    final result =
        await db.rawQuery('SELECT COUNT(*) as count FROM characters');
    return Sqflite.firstIntValue(result) ?? 0;
  }
}
