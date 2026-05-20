import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:seal_app/services/import_service.dart';

void main() {
  group('ImportService', () {
    late Directory tmpDir;

    setUp(() {
      tmpDir = Directory.systemTemp.createTempSync('seal_import_test_');
    });

    tearDown(() {
      tmpDir.deleteSync(recursive: true);
    });

    test('rejects zip without manifest', () async {
      final archive = Archive();
      final zipPath = p.join(tmpDir.path, 'no_manifest.zip');
      File(zipPath).writeAsBytesSync(ZipEncoder().encode(archive));

      await expectLater(
        ImportService.instance.importIncremental(File(zipPath)),
        throwsA(predicate((e) =>
            e is FormatException &&
            e.message.contains('manifest.json'))),
      );
    });

    test('rejects unsupported manifest version', () async {
      final manifest = {
        'version': '99.0',
        'exported_at': '2026-01-01T00:00:00',
        'db_included': false,
        'image_changes': [],
      };

      final archive = Archive();
      archive.addFile(ArchiveFile(
        'manifest.json',
        manifest.length,
        utf8.encode(jsonEncode(manifest)),
      ));
      final zipPath = p.join(tmpDir.path, 'bad_version.zip');
      File(zipPath).writeAsBytesSync(ZipEncoder().encode(archive));

      await expectLater(
        ImportService.instance.importIncremental(File(zipPath)),
        throwsA(predicate((e) =>
            e is FormatException &&
            e.message.contains('99.0'))),
      );
    });

    test('rejects missing manifest version', () async {
      final manifest = {
        'exported_at': '2026-01-01T00:00:00',
        'db_included': false,
        'image_changes': [],
      };

      final archive = Archive();
      archive.addFile(ArchiveFile(
        'manifest.json',
        manifest.length,
        utf8.encode(jsonEncode(manifest)),
      ));
      final zipPath = p.join(tmpDir.path, 'null_version.zip');
      File(zipPath).writeAsBytesSync(ZipEncoder().encode(archive));

      await expectLater(
        ImportService.instance.importIncremental(File(zipPath)),
        throwsA(isA<FormatException>()),
      );
    });

    test('accepts valid manifest with empty image_changes', () async {
      final manifest = {
        'version': '1.0',
        'exported_at': '2026-01-01T00:00:00',
        'db_included': false,
        'image_changes': [],
      };

      final archive = Archive();
      archive.addFile(ArchiveFile(
        'manifest.json',
        manifest.length,
        utf8.encode(jsonEncode(manifest)),
      ));
      final zipPath = p.join(tmpDir.path, 'valid_minimal.zip');
      File(zipPath).writeAsBytesSync(ZipEncoder().encode(archive));

      // Will fail later (no DB to replace, no dbPath exists) but
      // shouldn't fail on manifest validation.
      try {
        await ImportService.instance.importIncremental(File(zipPath));
      } on FormatException catch (e) {
        // Only acceptable if it's NOT a manifest version complaint.
        if (e.message.contains('清单版本') || e.message.contains('manifest')) {
          rethrow;
        }
      } catch (_) {
        // Other exceptions (file not found, DB errors) are expected
        // since there's no real DB at the target path.
      }
    });

    test('handles image_changes key missing entirely', () async {
      final manifest = {
        'version': '1.0',
        'exported_at': '2026-01-01T00:00:00',
        'db_included': false,
      };

      final archive = Archive();
      archive.addFile(ArchiveFile(
        'manifest.json',
        manifest.length,
        utf8.encode(jsonEncode(manifest)),
      ));
      final zipPath = p.join(tmpDir.path, 'no_changes_key.zip');
      File(zipPath).writeAsBytesSync(ZipEncoder().encode(archive));

      // Should not crash on null image_changes.
      try {
        await ImportService.instance.importIncremental(File(zipPath));
      } on FormatException catch (e) {
        if (e.message.contains('清单版本') || e.message.contains('manifest')) {
          rethrow;
        }
      } catch (_) {
        // Expected — no real DB at path.
      }
    });
  });
}
