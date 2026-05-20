import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../database/database_helper.dart';

class ImportResult {
  const ImportResult({
    this.dbReplaced = false,
    this.imagesAdded = 0,
    this.imagesDeleted = 0,
    this.errors = const [],
    this.backupPath,
  });

  final bool dbReplaced;
  final int imagesAdded;
  final int imagesDeleted;
  final List<String> errors;
  final String? backupPath;

  bool get hasErrors => errors.isNotEmpty;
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

  /// Imports an incremental update zip file.
  ///
  /// Returns [ImportResult] with counts and any non-fatal errors.
  /// Throws on fatal errors (corrupt zip, missing manifest, version mismatch).
  Future<ImportResult> importIncremental(File zipFile) async {
    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final manifestFile = archive.findFile('manifest.json');
    if (manifestFile == null) {
      throw const FormatException('zip 包中缺少 manifest.json');
    }

    final manifestStr = utf8.decode(manifestFile.content as List<int>);
    final manifest = jsonDecode(manifestStr) as Map<String, dynamic>;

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
    var imagesAdded = 0;
    var imagesDeleted = 0;

    // Backup current DB before any modification.
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = await _db.dbPath;
    final backupPath = '$path.backup_$timestamp';

    // Close DB.
    await _db.close();

    try {
      await _db.backup(backupPath);
      _lastBackupPath = backupPath;
    } catch (e) {
      // Non-fatal: backup failure shouldn't block import.
      errors.add('备份数据库失败: $e');
    }

    try {
      // Process images first (before DB replacement).
      if (imageChanges.isNotEmpty) {
        final imagesDir = await _sealImagesDir;
        final dir = Directory(imagesDir);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }

        for (final change in imageChanges) {
          final action = change['action'] as String?;
          final filename = change['filename'] as String?;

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
              await File(p.join(imagesDir, safeName))
                  .writeAsBytes(imageBytes);
              imagesAdded++;

            case 'delete':
              final target = File(p.join(imagesDir, safeName));
              if (await target.exists()) {
                await target.delete();
              }
              imagesDeleted++;

            default:
              errors.add('未知操作: $action（文件: $safeName）');
          }
        }
      }

      // Replace DB.
      var dbReplaced = false;
      final dbEntry = archive.findFile('seal_characters.db');
      if (dbEntry != null && dbIncluded) {
        final dbBytes = dbEntry.content as List<int>;
        final tempDb = File(p.join(
          (await getTemporaryDirectory()).path,
          'seal_characters_import.db',
        ));
        await tempDb.writeAsBytes(dbBytes);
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

      _lastBackupPath = null;
      return ImportResult(
        dbReplaced: dbReplaced,
        imagesAdded: imagesAdded,
        imagesDeleted: imagesDeleted,
        errors: errors,
        backupPath: backupPath,
      );
    } catch (e) {
      // Restore from backup on failure.
      if (_lastBackupPath != null) {
        try {
          await _db.restoreFromBackup(_lastBackupPath!);
        } catch (_) {}
      }
      _lastBackupPath = null;
      rethrow;
    }
  }
}
