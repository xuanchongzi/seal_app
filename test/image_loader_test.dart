import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:seal_app/services/image_loader.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.path);
  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

Future<Uint8List> _encodePng(ui.Image image) async {
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  if (byteData == null) throw StateError('Failed to encode PNG');
  return byteData.buffer.asUint8List();
}

Future<ui.Image> _create1x1Image() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..color = const ui.Color(0xFFFFFFFF);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 1, 1), paint);
  final picture = recorder.endRecording();
  final image = await picture.toImage(1, 1);
  picture.dispose();
  return image;
}

void main() {
  group('ImageLoader', () {
    late Directory tmpDir;
    late Directory imagesDir;

    setUp(() async {
      tmpDir = Directory.systemTemp.createTempSync('seal_img_test_');
      imagesDir = Directory(p.join(tmpDir.path, 'seal_images'));
      await imagesDir.create();
      PathProviderPlatform.instance = _FakePathProvider(tmpDir.path);
    });

    tearDown(() {
      ImageLoader.instance.dispose();
      tmpDir.deleteSync(recursive: true);
      PathProviderPlatform.instance = PathProviderPlatform.instance;
    });

    test('returns null for missing file and missing asset', () async {
      final result = await ImageLoader.instance.loadImage('nonexistent.webp');
      expect(result, isNull);
    });

    test('resolves image from filesystem by basename', () async {
      final image = await _create1x1Image();
      final pngBytes = await _encodePng(image);
      image.dispose();

      final filePath = p.join(imagesDir.path, 'from_disk.png');
      await File(filePath).writeAsBytes(pngBytes);

      // Call with full asset-style path; should resolve basename from filesystem.
      final result = await ImageLoader.instance
          .loadImage('assets/seal_images/from_disk.png');
      expect(result, isNotNull);
      expect(result!.width, 1);
      expect(result.height, 1);
    });
  });
}
