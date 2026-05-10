"""Build seal_characters.db from zhuanshu.json."""
import json
import sqlite3
import os
import sys

def main():
    project_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    json_path = os.path.join(project_root, 'assets', 'seal_images', 'zhuanshu.json')
    db_dir = os.path.join(project_root, 'assets', 'db')
    db_path = os.path.join(db_dir, 'seal_characters.db')

    os.makedirs(db_dir, exist_ok=True)

    print(f'Reading JSON: {json_path}')
    with open(json_path, 'r', encoding='utf-8') as f:
        data = json.load(f)

    characters = data.get('characters', [])
    print(f'Found {len(characters)} characters')

    if os.path.exists(db_path):
        os.remove(db_path)

    conn = sqlite3.connect(db_path)
    cursor = conn.cursor()

    cursor.execute('''CREATE TABLE characters (
        id          INTEGER PRIMARY KEY,
        char_text   TEXT    NOT NULL UNIQUE,
        image_path  TEXT    NOT NULL,
        simplified  TEXT    NOT NULL DEFAULT '',
        traditional TEXT    NOT NULL DEFAULT '',
        variants    TEXT    DEFAULT '[]',
        description TEXT    DEFAULT '',
        style       TEXT    DEFAULT 'default'
    )''')

    cursor.execute('CREATE INDEX IF NOT EXISTS idx_char_text ON characters(char_text)')
    cursor.execute('CREATE INDEX IF NOT EXISTS idx_simplified ON characters(simplified)')
    cursor.execute('CREATE INDEX IF NOT EXISTS idx_traditional ON characters(traditional)')

    count = 0
    for ch in characters:
        variants = json.dumps(ch.get('variants', []), ensure_ascii=False)
        cursor.execute('''INSERT OR IGNORE INTO characters
            (id, char_text, image_path, simplified, traditional, variants, description, style)
            VALUES (?, ?, ?, ?, ?, ?, ?, 'default')''',
            (
                ch['id'],
                ch.get('character') or ch.get('characte', ''),
                ch['imagePath'],
                ch.get('simplified', ''),
                ch.get('traditional', ''),
                variants,
                ch.get('description', ''),
            ))
        count += 1
        if count % 1000 == 0:
            print(f'  Inserted {count}/{len(characters)}...')

    conn.commit()
    conn.close()

    size_mb = os.path.getsize(db_path) / (1024 * 1024)
    print(f'Done. Database: {db_path} ({size_mb:.1f} MB)')
    return 0

if __name__ == '__main__':
    sys.exit(main())
