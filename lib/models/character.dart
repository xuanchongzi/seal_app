import 'dart:convert';

class Character {
  final int id;
  final String charText;
  final String imagePath;
  final String simplified;
  final String traditional;
  final List<String> variants;
  final String description;
  final String style;

  const Character({
    required this.id,
    required this.charText,
    required this.imagePath,
    this.simplified = '',
    this.traditional = '',
    this.variants = const [],
    this.description = '',
    this.style = 'default',
  });

  factory Character.fromMap(Map<String, dynamic> map) {
    return Character(
      id: map['id'] as int,
      charText: map['char_text'] as String,
      imagePath: map['image_path'] as String,
      simplified: map['simplified'] as String? ?? '',
      traditional: map['traditional'] as String? ?? '',
      variants: _parseVariants(map['variants'] as String?),
      description: map['description'] as String? ?? '',
      style: map['style'] as String? ?? 'default',
    );
  }

  static List<String> _parseVariants(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'char_text': charText,
      'image_path': imagePath,
      'simplified': simplified,
      'traditional': traditional,
      'variants': jsonEncode(variants),
      'description': description,
      'style': style,
    };
  }

  int matchPriority(String input) {
    if (charText == input) return 3;
    if (traditional == input) return 2;
    if (simplified == input) return 1;
    if (variants.contains(input)) return 0;
    return -1;
  }

  String matchLabel(String input) {
    if (charText == input) return '原文';
    if (traditional == input) return '繁体';
    if (simplified == input) return '简体';
    if (variants.contains(input)) return '异体';
    return '未知';
  }

  Character copyWith({
    String? simplified,
    String? traditional,
    List<String>? variants,
    String? description,
  }) {
    return Character(
      id: id,
      charText: charText,
      imagePath: imagePath,
      simplified: simplified ?? this.simplified,
      traditional: traditional ?? this.traditional,
      variants: variants ?? this.variants,
      description: description ?? this.description,
      style: style,
    );
  }

  @override
  String toString() => 'Character($charText, ${variants.length} variants)';
}
