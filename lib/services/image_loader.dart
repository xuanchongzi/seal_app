import 'dart:ui' as ui;
import 'package:flutter/services.dart';

class ImageLoader {
  static const _maxCacheSize = 30;

  ImageLoader._();
  static final instance = ImageLoader._();

  final Map<String, ui.Image> _cache = {};

  /// Loads an image from the asset bundle. Returns null if the asset
  /// does not exist or cannot be decoded.
  Future<ui.Image?> loadImage(String assetPath) async {
    if (_cache.containsKey(assetPath)) {
      return _cache[assetPath];
    }

    try {
      final data = await rootBundle.load(assetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      final image = frame.image;

      if (_cache.length >= _maxCacheSize) {
        _cache.remove(_cache.keys.first);
      }
      _cache[assetPath] = image;
      return image;
    } catch (_) {
      return null;
    }
  }

  /// Load multiple images, skipping any that fail to load.
  /// Returns only the successfully loaded images.
  Future<List<ui.Image>> loadImages(List<String> paths) async {
    final images = <ui.Image>[];
    for (final path in paths) {
      final img = await loadImage(path);
      if (img != null) {
        images.add(img);
      }
    }
    return images;
  }

  /// Load multiple images and return a map of path → Image.
  /// Only successfully loaded images are included.
  Future<Map<String, ui.Image>> loadImageMap(List<String> paths) async {
    final map = <String, ui.Image>{};
    final unique = paths.toSet().toList();
    for (final path in unique) {
      final img = await loadImage(path);
      if (img != null) {
        map[path] = img;
      }
    }
    return map;
  }

  void dispose() {
    for (final img in _cache.values) {
      img.dispose();
    }
    _cache.clear();
  }
}
