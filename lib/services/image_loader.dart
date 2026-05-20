import 'dart:io';
import 'dart:ui' as ui;
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ImageLoader {
  static const _maxCacheSize = 30;
  static const _bundleAsset = 'assets/seal_bundle/seal_images.zip';

  ImageLoader._();
  static final instance = ImageLoader._();

  final Map<String, ui.Image> _cache = {};
  String? _imagesDir;
  bool _extracting = false;
  bool _extracted = false;

  /// The filesystem directory where extracted seal images live.
  /// Returns null if extraction hasn't completed yet.
  String? get imagesDirSync => _imagesDir;

  /// The filesystem directory where extracted seal images live.
  /// Triggers bundle extraction on first access.
  Future<String> get imagesDir async {
    if (_imagesDir != null) return _imagesDir!;
    final dir = await getApplicationDocumentsDirectory();
    _imagesDir = p.join(dir.path, 'seal_images');
    await _extractBundleIfNeeded();
    return _imagesDir!;
  }

  /// Ensures the seal image bundle has been extracted to the documents
  /// directory. Safe to call multiple times; extraction runs only once.
  Future<void> ensureExtracted() => imagesDir;

  /// Extracts [seal_images.zip] from the asset bundle into the documents
  /// directory on first launch. Subsequent calls are no-ops.
  Future<void> _extractBundleIfNeeded() async {
    if (_extracted || _extracting) return;

    final imagesDir = _imagesDir!;
    final dir = Directory(imagesDir);
    if (await dir.exists()) {
      final hasFiles = await dir.list().any((e) => e.path.endsWith('.webp'));
      if (hasFiles) {
        _extracted = true;
        return;
      }
    }

    _extracting = true;
    try {
      await dir.create(recursive: true);

      final data = await rootBundle.load(_bundleAsset);
      final bytes = data.buffer.asUint8List();
      final archive = ZipDecoder().decodeBytes(bytes);

      var count = 0;
      for (final entry in archive) {
        if (entry.isFile && entry.name.endsWith('.webp')) {
          final file = File(p.join(imagesDir, p.basename(entry.name)));
          await file.writeAsBytes(entry.content as List<int>);
          count++;
        }
      }

      _extracted = true;
      debugPrint('[ImageLoader] Extracted $count files from bundle');
    } on FlutterError catch (e) {
      debugPrint('[ImageLoader] Bundle not found: $e');
    } catch (e) {
      debugPrint('[ImageLoader] Extraction failed: $e');
    } finally {
      _extracting = false;
    }
  }

  /// Loads an image, trying the file system first, then the asset bundle
  /// with the reconstructed path, then the original [assetPath] directly.
  Future<ui.Image?> loadImage(String assetPath) async {
    // ignore: avoid_print
    debugPrint('[ImageLoader] loadImage: $assetPath');
    if (_cache.containsKey(assetPath)) {
      return _cache[assetPath];
    }

    final filename = p.basename(assetPath);
    if (filename.isEmpty) return null;

    // 1) Try file system first (extracted or imported images).
    final dir = await imagesDir;
    final file = File(p.join(dir, filename));
    if (await file.exists()) {
      final bytes = await file.readAsBytes();
      final image = await _decodeImage(bytes);
      if (image != null) {
        _addToCache(assetPath, image);
        return image;
      }
    }

    // 2) Try asset bundle with reconstructed path.
    final reconstructed = 'assets/seal_images/$filename';
    final image = await _loadFromAsset(reconstructed);
    if (image != null) {
      _addToCache(assetPath, image);
      return image;
    }

    // 3) If the reconstructed path differs from the original, try the
    //    original path directly (handles non-standard path formats).
    if (reconstructed != assetPath) {
      final image = await _loadFromAsset(assetPath);
      if (image != null) {
        _addToCache(assetPath, image);
        return image;
      }
    }

    debugPrint('[ImageLoader] Failed to load: $assetPath');
    return null;
  }

  Future<ui.Image?> _loadFromAsset(String key) async {
    try {
      final data = await rootBundle.load(key);
      return _decodeImage(data.buffer.asUint8List());
    } on FlutterError catch (e) {
      debugPrint('[ImageLoader] Asset not found "$key": $e');
      return null;
    } catch (e) {
      debugPrint('[ImageLoader] Error loading "$key": $e');
      return null;
    }
  }

  Future<ui.Image?> _decodeImage(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    } on Exception catch (e) {
      debugPrint('[ImageLoader] Decode failed: $e');
      return null;
    }
  }

  void _addToCache(String key, ui.Image image) {
    if (_cache.length >= _maxCacheSize) {
      final first = _cache.keys.first;
      _cache[first]?.dispose();
      _cache.remove(first);
    }
    _cache[key] = image;
  }

  /// Load multiple images, skipping any that fail to load.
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
    _imagesDir = null;
    _extracted = false;
  }
}
