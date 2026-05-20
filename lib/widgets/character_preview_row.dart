import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../models/character.dart';
import '../services/image_loader.dart';

class CharacterPreviewRow extends StatelessWidget {
  final List<List<String>> lineChars;
  final Map<String, List<Character>> matches;
  final Map<String, Character> selection;
  final bool lookupLoading;
  final void Function(String charText, Character character) onSelectionChanged;

  const CharacterPreviewRow({
    super.key,
    required this.lineChars,
    this.matches = const {},
    this.selection = const {},
    this.lookupLoading = false,
    required this.onSelectionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final totalChars = lineChars.fold<int>(0, (s, l) => s + l.length);
    if (totalChars == 0) return const SizedBox.shrink();

    return SizedBox(
      height: (80.0 * lineChars.length).clamp(80, 320),
      child: ListView.builder(
        itemCount: lineChars.length,
        itemBuilder: (context, lineIndex) {
          final line = lineChars[lineIndex];
          if (line.isEmpty) return const SizedBox(height: 80);

          return SizedBox(
            height: 80,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: line.length,
              itemBuilder: (context, charIndex) {
                final char = line[charIndex];
                return _buildCharCell(context, char);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildCharCell(BuildContext context, String char) {
    final candidates = matches[char];
    final selected = selection[char];

    // Loading state
    if (lookupLoading && candidates == null) {
      return _charCell(
        child: const Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 1.5),
          ),
        ),
        label: char,
        labelColor: Colors.grey,
      );
    }

    // Not found
    if (candidates == null || candidates.isEmpty || selected == null) {
      return _charCell(
        backgroundColor: Colors.grey.shade100,
        child: const Center(
          child: Icon(Icons.help_outline, color: Colors.grey),
        ),
        label: char,
        labelColor: Colors.grey,
      );
    }

    // Found — build cell with optional badge
    final hasAlternatives = candidates.length > 1;
    final cell = Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.green.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _SealImage(path: selected.imagePath),
            if (hasAlternatives)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: Colors.orange.shade700,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(6),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '${candidates.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return GestureDetector(
      onTap: hasAlternatives
          ? () => _showVariantPicker(context, char, candidates, selected)
          : null,
      child: _charCell(
        child: cell,
        label: selected.charText,
      ),
    );
  }

  Widget _charCell({
    required Widget child,
    String? label,
    Color? labelColor,
    Color? backgroundColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
              color: backgroundColor,
            ),
            child: child,
          ),
          const SizedBox(height: 2),
          if (label != null)
            Text(
              label,
              style: TextStyle(fontSize: 12, color: labelColor),
            ),
        ],
      ),
    );
  }

  void _showVariantPicker(
    BuildContext context,
    String charText,
    List<Character> alternatives,
    Character current,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '选择 "$charText" 的篆书字体',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 140,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: alternatives.length,
                itemBuilder: (_, i) {
                  final alt = alternatives[i];
                  final isSelected = alt.id == current.id;
                  return GestureDetector(
                    onTap: () {
                      onSelectionChanged(charText, alt);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 100,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: isSelected ? Colors.green : Colors.grey.shade300,
                          width: isSelected ? 2.5 : 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: _SealImage(path: alt.imagePath),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(alt.charText,
                              style: const TextStyle(fontSize: 12)),
                          Text(
                            alt.matchLabel(charText),
                            style: TextStyle(
                                fontSize: 10, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SealImage extends StatelessWidget {
  const _SealImage({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final dir = ImageLoader.instance.imagesDirSync;
    if (dir == null) {
      return const Center(
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 1.5),
        ),
      );
    }
    final filename = p.basename(path);
    final file = File(p.join(dir, filename));
    final exists = file.existsSync();
    // ignore: avoid_print
    debugPrint('[SealImage] path=$path filename=$filename -> $file (exists=$exists)');
    return Image.file(
      file,
      fit: BoxFit.contain,
      errorBuilder: (_, error, __) {
        // ignore: avoid_print
        debugPrint('[SealImage] error loading $file: $error');
        return const Center(child: Text('?'));
      },
    );
  }
}
