import 'package:flutter_test/flutter_test.dart';
import 'package:seal_app/models/character.dart';

void main() {
  group('Character model', () {
    test('fromMap and toMap round-trip', () {
      final map = {
        'id': 1,
        'char_text': '龍',
        'image_path': 'assets/seal_images/龍.png',
        'simplified': '龙',
        'traditional': '',
        'variants': '[]',
        'description': '',
        'style': 'default',
      };

      final character = Character.fromMap(map);
      final result = character.toMap();

      expect(result['char_text'], '龍');
      expect(result['simplified'], '龙');
      expect(result['style'], 'default');
    });

    test('fromMap handles null optional fields', () {
      final map = {
        'id': 1,
        'char_text': '門',
        'image_path': 'assets/seal_images/門.png',
        'simplified': null,
        'traditional': null,
        'variants': null,
        'description': null,
        'style': null,
      };

      final character = Character.fromMap(map);

      expect(character.charText, '門');
      expect(character.style, 'default');
      expect(character.simplified, '');
      expect(character.variants, isEmpty);
    });

    group('matchPriority', () {
      const char = Character(
        id: 1,
        charText: '龍',
        imagePath: 'assets/seal_images/龍.png',
        simplified: '龙',
        traditional: '龍',
        variants: ['龙', '龍'],
      );

      test('exact char_text match returns 3', () {
        expect(char.matchPriority('龍'), 3);
      });

      test('traditional match returns 2', () {
        expect(char.matchPriority('龍'), 3); // char_text matches first
        const t = Character(
          id: 2,
          charText: '龙简',
          imagePath: '',
          traditional: '龍',
        );
        expect(t.matchPriority('龍'), 2);
      });

      test('simplified match returns 1', () {
        expect(char.matchPriority('龙'), 1);
      });

      test('variants match returns 0', () {
        const v = Character(
          id: 3,
          charText: 'X',
          imagePath: '',
          variants: ['龙'],
        );
        expect(v.matchPriority('龙'), 0);
      });

      test('no match returns -1', () {
        expect(char.matchPriority('x'), -1);
      });
    });

    group('matchLabel', () {
      const char = Character(
        id: 1,
        charText: '龍',
        imagePath: '',
        simplified: '龙',
        traditional: '龍',
        variants: ['龙'],
      );

      test('returns correct labels', () {
        expect(char.matchLabel('龍'), '原文');
        expect(char.matchLabel('龙'), '简体');
        const t = Character(
          id: 2,
          charText: 'X',
          imagePath: '',
          traditional: '龍',
        );
        expect(t.matchLabel('龍'), '繁体');
        const v = Character(
          id: 3,
          charText: 'X',
          imagePath: '',
          variants: ['龙'],
        );
        expect(v.matchLabel('龙'), '异体');
      });
    });
  });
}
