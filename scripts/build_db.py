"""
Build seal_characters.db from a directory of PNG images.

Usage:
    python build_db.py --images ../assets/seal_images/ --output ../assets/db/seal_characters.db

Each image filename (without extension) should be a single Chinese character.
The script extracts image dimensions and computes Unicode codepoints automatically.
"""

import argparse
import os
import sqlite3
import sys

try:
    from PIL import Image
except ImportError:
    print("Error: Pillow is required. Install it with: pip install pillow")
    sys.exit(1)


def get_char_code(char: str) -> str:
    return f"U+{ord(char):04X}"


def build_database(image_dir: str, output_path: str):
    if not os.path.isdir(image_dir):
        print(f"Error: image directory not found: {image_dir}")
        sys.exit(1)

    os.makedirs(os.path.dirname(output_path), exist_ok=True)

    conn = sqlite3.connect(output_path)
    cursor = conn.cursor()

    cursor.execute("""
        CREATE TABLE IF NOT EXISTS characters (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            char_text   TEXT    NOT NULL UNIQUE,
            image_path  TEXT    NOT NULL,
            style       TEXT    DEFAULT 'default',
            char_code   TEXT    NOT NULL,
            width       INTEGER,
            height      INTEGER,
            added_date  TEXT    DEFAULT (datetime('now')),
            metadata    TEXT
        )
    """)
    cursor.execute(
        "CREATE INDEX IF NOT EXISTS idx_char_text ON characters(char_text)"
    )
    cursor.execute(
        "CREATE INDEX IF NOT EXISTS idx_char_code ON characters(char_code)"
    )

    count = 0
    for filename in sorted(os.listdir(image_dir)):
        if not filename.lower().endswith(".png"):
            continue

        name = os.path.splitext(filename)[0]
        if len(name) != 1:
            print(f"  Skipping '{filename}': filename must be a single character")
            continue

        filepath = os.path.join(image_dir, filename)
        try:
            with Image.open(filepath) as img:
                width, height = img.size
        except Exception as e:
            print(f"  Skipping '{filename}': cannot read image ({e})")
            continue

        asset_path = f"assets/seal_images/{filename}"
        char_code = get_char_code(name)

        try:
            cursor.execute(
                """INSERT OR REPLACE INTO characters
                   (char_text, image_path, char_code, width, height)
                   VALUES (?, ?, ?, ?, ?)""",
                (name, asset_path, char_code, width, height),
            )
            count += 1
            print(f"  {name}  {char_code}  {width}x{height}")
        except Exception as e:
            print(f"  Error inserting '{name}': {e}")

    conn.commit()
    conn.close()
    print(f"\nDone. {count} characters written to {output_path}")


def main():
    parser = argparse.ArgumentParser(
        description="Build seal_characters.db from PNG images"
    )
    parser.add_argument(
        "--images", required=True, help="Directory containing PNG images"
    )
    parser.add_argument(
        "--output", required=True, help="Output path for seal_characters.db"
    )
    args = parser.parse_args()
    build_database(args.images, args.output)


if __name__ == "__main__":
    main()
