import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/character.dart';

class CharacterDetailScreen extends StatefulWidget {
  final Character character;

  const CharacterDetailScreen({super.key, required this.character});

  @override
  State<CharacterDetailScreen> createState() => _CharacterDetailScreenState();
}

class _CharacterDetailScreenState extends State<CharacterDetailScreen> {
  final _db = DatabaseHelper.instance;
  late TextEditingController _simplifiedCtrl;
  late TextEditingController _traditionalCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _variantInputCtrl;
  late List<String> _variants;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _simplifiedCtrl = TextEditingController(text: widget.character.simplified);
    _traditionalCtrl =
        TextEditingController(text: widget.character.traditional);
    _descriptionCtrl =
        TextEditingController(text: widget.character.description);
    _variantInputCtrl = TextEditingController();
    _variants = List.from(widget.character.variants);
  }

  @override
  void dispose() {
    _simplifiedCtrl.dispose();
    _traditionalCtrl.dispose();
    _descriptionCtrl.dispose();
    _variantInputCtrl.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  void _addVariant() {
    final text = _variantInputCtrl.text.trim();
    if (text.isEmpty) return;
    final chars = text.split(RegExp(r'[,，、\s]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    for (final c in chars) {
      if (!_variants.contains(c)) {
        _variants.add(c);
      }
    }
    _variantInputCtrl.clear();
    _markDirty();
    setState(() {});
  }

  void _removeVariant(String v) {
    _variants.remove(v);
    _markDirty();
    setState(() {});
  }

  Future<void> _save() async {
    final updated = widget.character.copyWith(
      simplified: _simplifiedCtrl.text.trim(),
      traditional: _traditionalCtrl.text.trim(),
      variants: _variants,
      description: _descriptionCtrl.text.trim(),
    );
    await _db.updateCharacter(updated);
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已保存'), backgroundColor: Colors.green),
    );
    Navigator.of(context).pop(updated);
  }

  Future<bool> _onWillPop() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('未保存'),
        content: const Text('有未保存的修改，确定返回吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('继续编辑'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('放弃'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ch = widget.character;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(ch.charText),
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.onPrimaryContainer,
          actions: [
            if (_dirty)
              IconButton(
                icon: const Icon(Icons.save),
                tooltip: '保存',
                onPressed: _save,
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Thumbnail
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Image.asset(
                    ch.imagePath,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        const Center(child: Icon(Icons.broken_image, size: 48)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text('ID: ${ch.id}  |  ${ch.charText}',
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 24),

              // Simplified
              TextField(
                controller: _simplifiedCtrl,
                onChanged: (_) => _markDirty(),
                decoration: const InputDecoration(
                  labelText: '简体',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),

              // Traditional
              TextField(
                controller: _traditionalCtrl,
                onChanged: (_) => _markDirty(),
                decoration: const InputDecoration(
                  labelText: '繁体',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),

              // Variants
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _variantInputCtrl,
                      onSubmitted: (_) => _addVariant(),
                      decoration: const InputDecoration(
                        labelText: '异体字（回车添加）',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: IconButton.filled(
                      onPressed: _addVariant,
                      icon: const Icon(Icons.add),
                    ),
                  ),
                ],
              ),
              if (_variants.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _variants.map((v) {
                      return Chip(
                        label: Text(v, style: const TextStyle(fontSize: 13)),
                        deleteIcon: const Icon(Icons.close, size: 16),
                        onDeleted: () => _removeVariant(v),
                        visualDensity: VisualDensity.compact,
                      );
                    }).toList(),
                  ),
                ),
              ],
              const SizedBox(height: 12),

              // Description
              TextField(
                controller: _descriptionCtrl,
                onChanged: (_) => _markDirty(),
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '描述',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _dirty
            ? SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save),
                      label: const Text('保存'),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
