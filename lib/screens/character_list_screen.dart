import 'dart:async';
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/character.dart';
import 'character_detail_screen.dart';

class CharacterListScreen extends StatefulWidget {
  const CharacterListScreen({super.key});

  @override
  State<CharacterListScreen> createState() => _CharacterListScreenState();
}

class _CharacterListScreenState extends State<CharacterListScreen> {
  final _db = DatabaseHelper.instance;
  final _scrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();

  final _items = <Character>[];
  bool _loading = false;
  bool _hasMore = true;
  int _totalCount = 0;
  String _query = '';
  Timer? _debounce;

  static const _pageSize = 100;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _loadTotal();
    _loadMore();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadTotal() async {
    final count = await _db.getCharacterCount();
    if (mounted) setState(() => _totalCount = count);
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);

    final batch = _query.isEmpty
        ? await _db.getAllCharactersPaginated(
            limit: _pageSize,
            offset: _items.length,
          )
        : await _db.searchCharacters(
            _query,
            limit: _pageSize,
            offset: _items.length,
          );

    if (!mounted) return;
    setState(() {
      _items.addAll(batch);
      _hasMore = batch.length >= _pageSize;
      _loading = false;
    });
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        _query = text.trim();
        _items.clear();
        _hasMore = true;
      });
      _loadMore();
    });
  }

  void _openDetail(Character ch) async {
    final updated = await Navigator.of(context).push<Character>(
      MaterialPageRoute(builder: (_) => CharacterDetailScreen(character: ch)),
    );
    if (updated != null) {
      setState(() {
        final idx = _items.indexWhere((e) => e.id == updated.id);
        if (idx >= 0) _items[idx] = updated;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('字库 ($_totalCount)'),
        backgroundColor: theme.colorScheme.primaryContainer,
        foregroundColor: theme.colorScheme.onPrimaryContainer,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: '搜索汉字…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
          Expanded(
            child: _items.isEmpty && !_loading
                ? Center(
                    child: Text(
                      _query.isEmpty ? '字库为空' : '没有匹配 "$_query" 的字符',
                      style: theme.textTheme.bodyLarge,
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    itemCount: _items.length + (_loading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= _items.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }
                      return _buildItem(_items[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(Character ch) {
    final hasMeta = ch.simplified.isNotEmpty ||
        ch.traditional.isNotEmpty ||
        ch.variants.isNotEmpty ||
        ch.description.isNotEmpty;

    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.asset(
          ch.imagePath,
          width: 40,
          height: 40,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.broken_image, size: 40, color: Colors.grey),
        ),
      ),
      title: Text(ch.charText, style: const TextStyle(fontSize: 18)),
      subtitle: hasMeta
          ? Text(
              [
                if (ch.simplified.isNotEmpty) '简:${ch.simplified}',
                if (ch.traditional.isNotEmpty) '繁:${ch.traditional}',
                if (ch.variants.isNotEmpty) '异:${ch.variants.length}',
              ].join('  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _openDetail(ch),
    );
  }
}
