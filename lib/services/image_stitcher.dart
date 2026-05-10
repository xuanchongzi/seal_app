import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

enum LayoutDirection { horizontal, vertical }

enum ReadingDirection { ltr, rtl }

class ImageStitcher {
  final double cellSize;
  final LayoutDirection layout;
  final ReadingDirection reading;

  const ImageStitcher({
    this.cellSize = 200.0,
    this.layout = LayoutDirection.horizontal,
    this.reading = ReadingDirection.ltr,
  });

  Future<Uint8List?> stitch(List<ui.Image> images) async {
    if (images.isEmpty) return null;
    final lines = [images];
    return stitchMultiLine(lines);
  }

  Future<Uint8List?> stitchMultiLine(List<List<ui.Image>> lineImages) async {
    if (lineImages.isEmpty) return null;
    if (layout == LayoutDirection.vertical) {
      return _stitchVertical(lineImages);
    }
    return _stitchHorizontal(lineImages);
  }

  (double, double, double, double) _fitInCell(ui.Image img) {
    final ar = img.width / img.height;
    double dw, dh;
    if (ar >= 1.0) {
      dw = cellSize;
      dh = cellSize / ar;
    } else {
      dh = cellSize;
      dw = cellSize * ar;
    }
    final dx = (cellSize - dw) / 2;
    final dy = (cellSize - dh) / 2;
    return (dx, dy, dw, dh);
  }

  void _drawCell(Canvas canvas, ui.Image img, double cellX, double cellY) {
    final (dx, dy, dw, dh) = _fitInCell(img);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(cellX + dx, cellY + dy, dw, dh),
      Paint(),
    );
  }

  // ── Horizontal layout ──────────────────────────────────────

  Future<Uint8List?> _stitchHorizontal(List<List<ui.Image>> lineImages) async {
    final maxCells = lineImages.fold<int>(0, (m, l) => max(m, l.length));
    final totalWidth = maxCells * cellSize;
    final halfGap = cellSize / 2;
    final totalHeight = lineImages.length * cellSize +
        (lineImages.length - 1) * halfGap;
    final recordW = totalWidth.ceil();
    final recordH = totalHeight.ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, totalWidth, totalHeight),
      Paint()..color = Colors.white,
    );

    for (var li = 0; li < lineImages.length; li++) {
      final line = lineImages[li];
      final cellY = li * (cellSize + halfGap);

      for (var ci = 0; ci < line.length; ci++) {
        double cellX;
        if (reading == ReadingDirection.rtl) {
          cellX = (maxCells - 1 - ci) * cellSize;
        } else {
          cellX = ci * cellSize;
        }
        _drawCell(canvas, line[ci], cellX, cellY);
      }
    }

    final picture = recorder.endRecording();
    final result = await picture.toImage(recordW, recordH);
    picture.dispose();
    final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
    result.dispose();
    return bytes?.buffer.asUint8List();
  }

  // ── Vertical layout ────────────────────────────────────────

  Future<Uint8List?> _stitchVertical(List<List<ui.Image>> columns) async {
    final numColumns = columns.length;
    final maxCells = columns.fold<int>(0, (m, c) => max(m, c.length));
    final halfGap = cellSize / 2;
    final totalWidth = numColumns * cellSize + (numColumns - 1) * halfGap;
    final totalHeight = maxCells * cellSize;
    final recordW = totalWidth.ceil();
    final recordH = totalHeight.ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, totalWidth, totalHeight),
      Paint()..color = Colors.white,
    );

    for (var ci = 0; ci < columns.length; ci++) {
      final col = columns[ci];
      double cellX;
      if (reading == ReadingDirection.rtl) {
        // Right side = line 1 → column index (numColumns-1-ci) from left
        cellX = (numColumns - 1 - ci) * (cellSize + halfGap);
      } else {
        cellX = ci * (cellSize + halfGap);
      }

      for (var ri = 0; ri < col.length; ri++) {
        final cellY = ri * cellSize;
        _drawCell(canvas, col[ri], cellX, cellY);
      }
    }

    final picture = recorder.endRecording();
    final result = await picture.toImage(recordW, recordH);
    picture.dispose();
    final bytes = await result.toByteData(format: ui.ImageByteFormat.png);
    result.dispose();
    return bytes?.buffer.asUint8List();
  }
}
