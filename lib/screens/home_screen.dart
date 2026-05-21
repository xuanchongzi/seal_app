import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/character.dart';
import '../services/image_loader.dart';
import '../services/image_stitcher.dart';
import '../services/import_service.dart';
import '../widgets/character_preview_row.dart';
import 'about_screen.dart';
import 'character_list_screen.dart';
import 'result_screen.dart';

const kPlaceholderSentinel = '__placeholder__';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _controller = TextEditingController();
  final _db = DatabaseHelper.instance;

  List<List<String>> _lineChars = [];

  Map<String, List<Character>> _matches = {};
  Map<String, Character> _selection = {};
  bool _lookupLoading = false;

  bool _generating = false;
  bool _importing = false;
  String? _error;

  static const _cellSize = 200.0;

  LayoutDirection _layout = LayoutDirection.horizontal;
  ReadingDirection _reading = ReadingDirection.ltr;

  Timer? _debounceTimer;
  int _lookupGeneration = 0;

  @override
  void dispose() {
    _controller.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onTextChanged(String text) {
    final lines = text.split('\n');
    final lineChars = <List<String>>[];
    for (final line in lines) {
      final chars = line.characters.where((c) => c.trim().isNotEmpty).toList();
      if (chars.isNotEmpty) {
        lineChars.add(chars);
      }
    }
    setState(() {
      _lineChars = lineChars;
      _error = null;
    });
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), _refreshMatches);
  }

  Future<void> _refreshMatches() async {
    final unique = _lineChars.expand((l) => l).toSet().toList();
    if (unique.isEmpty) {
      setState(() {
        _matches = {};
        _selection = {};
        _lookupLoading = false;
      });
      return;
    }

    _lookupGeneration++;
    final gen = _lookupGeneration;

    setState(() => _lookupLoading = true);

    try {
      final matches = await _db.fuzzyLookupCharacters(unique);
      if (!mounted || gen != _lookupGeneration) return;

      final newSelection = <String, Character>{};
      for (final entry in matches.entries) {
        final char = entry.key;
        final candidates = entry.value;
        if (candidates.isEmpty) continue;
        if (_selection.containsKey(char) &&
            candidates.any((c) => c.id == _selection[char]!.id)) {
          newSelection[char] = _selection[char]!;
        } else {
          newSelection[char] = _pickDefault(candidates, char);
        }
      }

      setState(() {
        _matches = matches;
        _selection = newSelection;
        _lookupLoading = false;
      });
    } catch (e) {
      if (!mounted || gen != _lookupGeneration) return;
      setState(() {
        _lookupLoading = false;
        _error = '查找失败: $e';
      });
    }
  }

  Character _pickDefault(List<Character> candidates, String input) {
    candidates.sort((a, b) {
      final cmp = b.matchPriority(input).compareTo(a.matchPriority(input));
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });
    return candidates.first;
  }

  void _onSelectionChanged(String charText, Character character) {
    setState(() {
      _selection[charText] = character;
    });
  }

  Future<ui.Image> _createPlaceholderImage(double size) async {
    final si = size.toInt();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final borderPaint = Paint()
      ..color = Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRect(
      Rect.fromLTWH(0.5, 0.5, size - 1, size - 1),
      borderPaint,
    );
    final picture = recorder.endRecording();
    final img = await picture.toImage(si, si);
    picture.dispose();
    return img;
  }

  Future<void> _generate() async {
    if (_lineChars.isEmpty) return;

    setState(() {
      _generating = true;
      _error = null;
    });

    try {
      final missing = <String>{};
      final linePaths = <List<String>>[];
      for (final line in _lineChars) {
        final paths = <String>[];
        for (final char in line) {
          final selected = _selection[char];
          if (selected != null) {
            paths.add(selected.imagePath);
          } else {
            missing.add(char);
            paths.add(kPlaceholderSentinel);
          }
        }
        linePaths.add(paths);
      }

      final allRealPaths = linePaths
          .expand((p) => p)
          .where((p) => p != kPlaceholderSentinel)
          .toList();
      final imageMap = await ImageLoader.instance.loadImageMap(allRealPaths);
      final placeholderImg = await _createPlaceholderImage(_cellSize);

      final lineImages = <List<ui.Image>>[];
      for (final paths in linePaths) {
        final images = <ui.Image>[];
        for (final path in paths) {
          if (path == kPlaceholderSentinel) {
            images.add(placeholderImg);
          } else {
            final img = imageMap[path];
            if (img != null) images.add(img);
          }
        }
        lineImages.add(images);
      }

      if (!lineImages.any((line) => line.isNotEmpty)) {
        if (!mounted) return;
        final missingCount = missing.length;
        final pathCount = allRealPaths.length;
        String detail;
        if (pathCount == 0 && missingCount > 0) {
          detail = '共 $missingCount 个字符在字库中未找到';
        } else if (pathCount > 0) {
          detail = '共 $pathCount 个图片全部加载失败，请确认资源已正确打包';
        } else {
          detail = '请检查字库数据';
        }
        setState(() {
          _generating = false;
          _error = '没有可用的图片，$detail';
        });
        return;
      }

      final stitcher = ImageStitcher(
        cellSize: _cellSize,
        layout: _layout,
        reading: _reading,
      );
      final pngBytes = await stitcher.stitchMultiLine(lineImages);

      if (!mounted) return;

      if (pngBytes == null) {
        setState(() {
          _generating = false;
          _error = '图片拼接失败';
        });
        return;
      }

      final totalChars = _lineChars.fold<int>(0, (s, line) => s + line.length);

      setState(() => _generating = false);

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            pngBytes: pngBytes,
            missingChars: missing.toList(),
            totalChars: totalChars,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _generating = false;
        _error = '生成失败: $e';
      });
    }
  }

  Future<void> _onImportTap() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return;

    final filePath = result.files.first.path;
    if (filePath == null) return;

    _debounceTimer?.cancel();
    setState(() => _importing = true);

    try {
      final zipFile = File(filePath);
      final importResult =
          await ImportService.instance.importIncremental(zipFile);

      if (!mounted) return;

      // Preload the reopened database.
      await _db.database;

      // Invalidate image cache so imported images are loaded from disk.
      ImageLoader.instance.dispose();

      setState(() => _importing = false);

      if (!mounted) return;
      await _showImportResultDialog(importResult);
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _importing = false);
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Icon(Icons.error, color: Colors.red),
          content: Text('导入失败: ${e.message}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('确定'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _importing = false);
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Icon(Icons.error, color: Colors.red),
          content: Text('导入失败: $e'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('确定'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _showImportResultDialog(ImportResult r) async {
    final hasIssue = r.hasErrors;
    final noChange =
        !r.dbReplaced && r.imagesAdded == 0 && r.imagesDeleted == 0;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              hasIssue
                  ? Icons.warning_amber
                  : noChange
                      ? Icons.info_outline
                      : Icons.check_circle,
              color: hasIssue
                  ? Colors.orange
                  : noChange
                      ? Colors.grey
                      : Colors.green,
            ),
            const SizedBox(width: 8),
            Text(noChange ? '无变更' : '导入结果'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: _buildImportDetail(r),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  Widget _buildImportDetail(ImportResult r) {
    final sb = StringBuffer();

    if (r.dbReplaced && r.dbChanges != null) {
      final c = r.dbChanges!;
      sb.writeln('【数据库】已替换');
      sb.writeln('  替换前: ${c.beforeCount} 条');
      sb.writeln('  替换后: ${c.afterCount} 条');
      if (c.added.isNotEmpty) {
        sb.writeln('  新增字符 (${c.added.length}): '
            '${c.added.take(20).join("、")}'
            '${c.added.length > 20 ? "…" : ""}');
      }
      if (c.removed.isNotEmpty) {
        sb.writeln('  移除字符 (${c.removed.length}): '
            '${c.removed.take(20).join("、")}'
            '${c.removed.length > 20 ? "…" : ""}');
      }
      if (c.modified.isNotEmpty) {
        sb.writeln('  修改字符 (${c.modified.length}): '
            '${c.modified.take(20).join("、")}'
            '${c.modified.length > 20 ? "…" : ""}');
      }
      if (c.isEmpty) {
        sb.writeln('  (数据库内容无变化)');
      }
      sb.writeln();
    }

    if (r.imageDetails.isNotEmpty) {
      sb.writeln('【图片操作】');
      for (final d in r.imageDetails) {
        sb.writeln('  $d');
      }
      sb.writeln();
    }

    if (r.errors.isNotEmpty) {
      sb.writeln('【警告/错误】');
      for (final e in r.errors) {
        sb.writeln('  · $e');
      }
    }

    return Text(sb.toString().trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('篆书临摹'),
        backgroundColor: theme.colorScheme.primaryContainer,
        foregroundColor: theme.colorScheme.onPrimaryContainer,
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download),
            tooltip: '导入更新',
            onPressed: _importing ? null : _onImportTap,
          ),
          IconButton(
            icon: const Icon(Icons.book),
            tooltip: '字库管理',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const CharacterListScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: '关于',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AboutScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _controller,
                onChanged: _onTextChanged,
                maxLines: null,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: '输入汉字…（支持多行）',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.edit),
                  suffixIcon: _lineChars.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _controller.clear();
                            _onTextChanged('');
                          },
                        )
                      : null,
                ),
              ),
            ),
            if (_lineChars.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: CharacterPreviewRow(
                  lineChars: _lineChars,
                  matches: _matches,
                  selection: _selection,
                  lookupLoading: _lookupLoading,
                  onSelectionChanged: _onSelectionChanged,
                ),
              ),
            if (_lineChars.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12.0),
                child: _buildDirectionToggles(),
              ),
            const Spacer(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed:
                      _lineChars.isNotEmpty && !_generating && !_importing
                          ? _generate
                          : null,
                  icon: _generating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.image),
                  label: Text(_generating ? '生成中…' : '生成篆书图片'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDirectionToggles() {
    final labelStyle = TextStyle(
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('排列方向', style: labelStyle),
                const SizedBox(height: 4),
                SegmentedButton<LayoutDirection>(
                  segments: const [
                    ButtonSegment(
                      value: LayoutDirection.horizontal,
                      label: Text('横排'),
                      icon: Icon(Icons.view_column),
                    ),
                    ButtonSegment(
                      value: LayoutDirection.vertical,
                      label: Text('竖排'),
                      icon: Icon(Icons.view_stream),
                    ),
                  ],
                  selected: {_layout},
                  onSelectionChanged: (v) => setState(() => _layout = v.first),
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _layout == LayoutDirection.horizontal ? '阅读方向' : '列序',
                  style: labelStyle,
                ),
                const SizedBox(height: 4),
                SegmentedButton<ReadingDirection>(
                  segments: const [
                    ButtonSegment(
                      value: ReadingDirection.ltr,
                      label: Text('左→右'),
                      icon: Icon(Icons.arrow_forward),
                    ),
                    ButtonSegment(
                      value: ReadingDirection.rtl,
                      label: Text('右→左'),
                      icon: Icon(Icons.arrow_back),
                    ),
                  ],
                  selected: {_reading},
                  onSelectionChanged: (v) => setState(() => _reading = v.first),
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
