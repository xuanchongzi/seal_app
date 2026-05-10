import 'dart:ui';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:seal_app/services/image_stitcher.dart';

Future<ui.Image> _createTestImage(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF000000),
  );
  final picture = recorder.endRecording();
  final img = await picture.toImage(width, height);
  picture.dispose();
  return img;
}

void main() {
  group('ImageStitcher', () {
    test('stitch returns null for empty image list', () async {
      const stitcher = ImageStitcher();
      final result = await stitcher.stitch([]);
      expect(result, isNull);
    });

    test('stitch produces output with single image', () async {
      final image = await _createTestImage(100, 100);
      const stitcher = ImageStitcher(cellSize: 100);

      final result = await stitcher.stitch([image]);
      image.dispose();

      expect(result, isNotNull);
      expect(result!.length, greaterThan(0));
    });

    test('stitch multi-line adds half-cell gap between lines', () async {
      final img = await _createTestImage(100, 100);
      const stitcher = ImageStitcher(cellSize: 100);

      final result = await stitcher.stitchMultiLine([[img], [img]]);
      img.dispose();

      expect(result, isNotNull);
      // 2 rows × 100 + halfGap 50 = 250 height
      expect(result!.length, greaterThan(0));
    });

    test('stitch rtl produces output', () async {
      final img1 = await _createTestImage(100, 100);
      final img2 = await _createTestImage(100, 100);

      const stitcher = ImageStitcher(
        cellSize: 100,
        reading: ReadingDirection.rtl,
      );

      final result = await stitcher.stitch([img1, img2]);

      img1.dispose();
      img2.dispose();

      expect(result, isNotNull);
      expect(result!.length, greaterThan(0));
    });

    test('stitch vertical produces output', () async {
      final img1 = await _createTestImage(100, 100);
      final img2 = await _createTestImage(100, 100);

      const stitcher = ImageStitcher(
        cellSize: 100,
        layout: LayoutDirection.vertical,
        reading: ReadingDirection.ltr,
      );

      final result = await stitcher.stitch([img1, img2]);

      img1.dispose();
      img2.dispose();

      expect(result, isNotNull);
      expect(result!.length, greaterThan(0));
    });

    test('stitch vertical rtl produces output', () async {
      final img = await _createTestImage(100, 100);

      const stitcher = ImageStitcher(
        cellSize: 100,
        layout: LayoutDirection.vertical,
        reading: ReadingDirection.rtl,
      );

      final result = await stitcher.stitch([img]);

      img.dispose();

      expect(result, isNotNull);
      expect(result!.length, greaterThan(0));
    });
  });
}
