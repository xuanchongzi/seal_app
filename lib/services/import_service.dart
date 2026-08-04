import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../database/database_helper.dart';

class ImportResult {
  const ImportResult({
    this.dbReplaced = false,
    this.imagesAdded = 0,
    this.imagesDeleted = 0,
    this.errors = const [],
    this.dbChanges,
    this.imageDetails = const [],
    this.backupPath,
  });

  final bool dbReplaced;
  final int imagesAdded;
  final int imagesDeleted;
  final List<String> errors;

  /// Detailed per-character changes when DB was replaced.
  final DbChanges? dbChanges;

  /// Details for each image operation.
  final List<String> imageDetails;

  final String? backupPath;

  bool get hasErrors => errors.isNotEmpty;
}

class DbChanges {
  const DbChanges({
    this.beforeCount = 0,
    this.afterCount = 0,
    this.added = const [],
    this.removed = const [],
    this.modified = const [],
  });

  final int beforeCount;
  final int afterCount;
  final List<String> added;
  final List<String> removed;
  final List<String> modified;

  bool get isEmpty => added.isEmpty && removed.isEmpty && modified.isEmpty;
}

class ImportService {
  ImportService._();
  static final instance = ImportService._();

  static const _supportedVersion = '1.0';

  final _db = DatabaseHelper.instance;
  String? _lastBackupPath;

  Future<String> get _sealImagesDir async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, 'seal_images');
  }

  Future<ImportResult> importIncremental(File zipFile) async {
    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    // --- Validate manifest ---
    final manifestFile = archive.findFile('manifest.json');
    if (manifestFile == null) {
      throw const FormatException('zip 包中缺少 manifest.json');
    }

    final manifestStr = utf8.decode(manifestFile.content as List<int>);
    late final Map<String, dynamic> manifest;
    try {
      manifest = jsonDecode(manifestStr) as Map<String, dynamic>;
    } on FormatException {
      throw const FormatException('manifest.json 格式错误，无法解析');
    }

    final version = manifest['version'] as String?;
    if (version != _supportedVersion) {
      throw FormatException(
        '不支持的清单版本: $version（需要 $_supportedVersion，请升级 App）',
      );
    }

    final imageChanges = (manifest['image_changes'] as List<dynamic>?)
            ?.cast<Map<String, dynamic>>() ??
        [];
    final dbIncluded = manifest['db_included'] as bool? ?? false;
    final errors = <String>[];
    final imageDetails = <String>[];
    var imagesAdded = 0;
    var imagesDeleted = 0;

    // --- Backup current DB ---
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = await _db.dbPath;
    final backupPath = '$path.backup_$timestamp';

    await _db.close();

    try {
      await _db.backup(backupPath);
      _lastBackupPath = backupPath;
    } catch (e) {
      errors.add('备份数据库失败: $e');
    }

    try {
      // --- Process image changes ---
      if (imageChanges.isNotEmpty) {
        final imagesDir = await _sealImagesDir;
        final dir = Directory(imagesDir);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }

        for (final change in imageChanges) {
          final action = change['action'] as String?;
          final filename = change['filename'] as String?;
          final charText = change['char_text'] as String? ?? '?';

          if (filename == null || filename.isEmpty) {
            errors.add('清单中图片条目缺少 filename，已跳过');
            continue;
          }

          final safeName = p.basename(filename);
          if (safeName != filename) {
            errors.add('拒绝可疑文件名: $filename');
            continue;
          }

          switch (action) {
            case 'add':
              final entry = archive.findFile(safeName);
              if (entry == null) {
                errors.add('新增图片 $safeName 在 zip 中不存在');
                continue;
              }
              final imageBytes = entry.content as List<int>;
              final targetPath = p.join(imagesDir, safeName);
              await File(targetPath).writeAsBytes(imageBytes);
              imagesAdded++;
              imageDetails.add(
                  '新增图片: $safeName ($charText) — ${imageBytes.length} bytes');
              break;

            case 'delete':
              final target = File(p.join(imagesDir, safeName));
              if (await target.exists()) {
                await target.delete();
                imageDetails.add('删除图片: $safeName ($charText)');
              } else {
                imageDetails.add('跳过删除(不存在): $safeName');
              }
              imagesDeleted++;
              break;

            default:
              errors.add('未知操作: $action（文件: $safeName）');
          }
        }
      }

      // --- Replace DB with validation ---
      var dbReplaced = false;
      DbChanges? dbChanges;
      final dbEntry = archive.findFile('seal_characters.db');
      if (dbEntry != null && dbIncluded) {
        final dbBytes = dbEntry.content as List<int>;
        final tempDb = File(p.join(
          (await getTemporaryDirectory()).path,
          'seal_characters_import.db',
        ));
        await tempDb.writeAsBytes(dbBytes);

        try {
          dbChanges = await _validateAndCompare(tempDb.path);
        } catch (e) {
          await tempDb.delete();
          throw FormatException('数据库校验失败: $e');
        }

        try {
          await _db.replaceDatabase(tempDb);
          dbReplaced = true;
        } finally {
          try {
            await tempDb.delete();
          } catch (_) {}
        }
      } else if (dbIncluded) {
        errors.add('清单声明 db_included=true 但 zip 中缺少 seal_characters.db');
      }

      // --- Cross-check: for added images, ensure DB records exist. ---
      if (imagesAdded > 0) {
        for (final change in imageChanges) {
          if (change['action'] != 'add') continue;
          final charText = change['char_text'] as String?;
          final filename = change['filename'] as String?;
          if (charText == null || filename == null) continue;
          final found = await _db.lookupCharacter(charText);
          if (found == null) {
            try {
              await _db.insertCharacter(
                charText: charText,
                imagePath: 'assets/seal_images/$filename',
              );
              imageDetails.add('自动补录字符记录: $charText → $filename');
            } catch (e) {
              errors.add(
                '警告: 新增图片 "$filename" 对应字符 "$charText" '
                '自动补录失败: $e',
              );
            }
          }
        }
      }

      _lastBackupPath = null;
      return ImportResult(
        dbReplaced: dbReplaced,
        imagesAdded: imagesAdded,
        imagesDeleted: imagesDeleted,
        errors: errors,
        dbChanges: dbChanges,
        imageDetails: imageDetails,
        backupPath: backupPath,
      );
    } catch (e) {
      if (_lastBackupPath != null) {
        try {
          await _db.restoreFromBackup(_lastBackupPath!);
        } catch (_) {}
      }
      _lastBackupPath = null;
      rethrow;
    }
  }

  /// Validates the imported database schema and compares it against the
  /// current database, returning a detailed change summary.
  Future<DbChanges> _validateAndCompare(String importDbPath) async {
    final factory = databaseFactoryFfi;
    final importDb = await factory.openDatabase(importDbPath);

    try {
      // Validate schema.
      final tableCheck = await importDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='characters'",
      );
      if (tableCheck.isEmpty) {
        throw const FormatException('数据库中缺少 characters 表');
      }

      final afterCount =
          (await importDb.rawQuery('SELECT COUNT(*) FROM characters'))
                  .first
                  .values
                  .first as int? ??
              0;

      // Compare with current database (try to open from backup).
      var beforeCount = 0;
      final added = <String>[];
      final removed = <String>[];
      final modified = <String>[];

      try {
        final currentPath = await _db.dbPath;
        if (await File(currentPath).exists()) {
          final currentDb = await factory.openDatabase(currentPath);
          try {
            beforeCount =
                (await currentDb.rawQuery('SELECT COUNT(*) FROM characters'))
                        .first
                        .values
                        .first as int? ??
                    0;

            // Compare in-memory with sets.
            final oldRows = await currentDb
                .rawQuery('SELECT id, char_text, image_path FROM characters');
            final newRows = await importDb
                .rawQuery('SELECT id, char_text, image_path FROM characters');

            final oldByChar = <String, Map<String, dynamic>>{};
            for (final r in oldRows) {
              oldByChar[r['char_text'] as String] = r;
            }
            final newByChar = <String, Map<String, dynamic>>{};
            for (final r in newRows) {
              newByChar[r['char_text'] as String] = r;
            }

            // Added: in new but not in old.
            for (final char in newByChar.keys) {
              if (!oldByChar.containsKey(char)) {
                added.add(char);
              }
            }
            // Removed: in old but not in new.
            for (final char in oldByChar.keys) {
              if (!newByChar.containsKey(char)) {
                removed.add(char);
              }
            }
            // Modified: in both but different image_path.
            for (final char in newByChar.keys) {
              if (oldByChar.containsKey(char) && !removed.contains(char)) {
                if (oldByChar[char]!['image_path'] !=
                    newByChar[char]!['image_path']) {
                  modified.add(char);
                }
              }
            }
          } finally {
            await currentDb.close();
          }
        }
      } catch (_) {
        // Comparison is best-effort; don't block import.
      }

      return DbChanges(
        beforeCount: beforeCount,
        afterCount: afterCount,
        added: added,
        removed: removed,
        modified: modified,
      );
    } finally {
      await importDb.close();
    }
  }
}
