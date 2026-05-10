"""Convert seal images: RGB → grayscale, PNG → lossless WebP.

Steps:
1. Convert RGB/RGBA/P images to L (grayscale)
2. Save as lossless WebP
3. Update seal_characters.db image_path (.png → .webp)
4. Update zhuanshu.json imagePath (.png → .webp)
5. Delete old PNG files
"""

import json
import os
import sqlite3
import sys


def main():
    project_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    img_dir = os.path.join(project_root, 'assets', 'seal_images')
    db_path = os.path.join(project_root, 'assets', 'db', 'seal_characters.db')
    json_path = os.path.join(img_dir, 'zhuanshu.json')

    if not os.path.isdir(img_dir):
        print(f"Image directory not found: {img_dir}")
        return 1

    print(f"Images: {img_dir}")
    print(f"DB: {db_path}")
    print(f"JSON: {json_path}")

    try:
        from PIL import Image
    except ImportError:
        print("Pillow is required: pip install pillow")
        return 1

    png_files = [
        f for f in os.listdir(img_dir)
        if f.lower().endswith('.png')
    ]
    total = len(png_files)
    print(f"\nFound {total} PNG files")

    converted = 0
    skipped = 0
    errors = []
    old_to_new = {}  # filename without ext → (old_path, new_path)

    for i, filename in enumerate(png_files):
        png_path = os.path.join(img_dir, filename)
        name = os.path.splitext(filename)[0]
        webp_filename = name + '.webp'
        webp_path = os.path.join(img_dir, webp_filename)

        # Skip if WebP already exists (idempotent)
        if os.path.exists(webp_path):
            skipped += 1
            old_to_new[name] = (filename, webp_filename)
            continue

        try:
            with Image.open(png_path) as img:
                # Convert to grayscale (L) if needed
                if img.mode in ('RGBA', 'RGB', 'P', 'PA', 'LA'):
                    if img.mode in ('RGBA', 'PA', 'LA'):
                        # Composite on white background to handle alpha
                        bg = Image.new('RGB', img.size, (255, 255, 255))
                        if img.mode == 'RGBA':
                            bg.paste(img, mask=img.split()[3])
                        elif img.mode == 'LA':
                            bg.paste(img.convert('RGBA'), mask=img.split()[1])
                        else:  # PA
                            bg.paste(img.convert('RGBA'), mask=img.convert('RGBA').split()[3])
                        img = bg.convert('L')
                    elif img.mode == 'P':
                        img = img.convert('RGBA')
                        bg = Image.new('RGB', img.size, (255, 255, 255))
                        bg.paste(img, mask=img.split()[3])
                        img = bg.convert('L')
                    else:  # RGB
                        img = img.convert('L')

                img.save(webp_path, format='WEBP', lossless=True)

            converted += 1
            old_to_new[name] = (filename, webp_filename)

        except Exception as e:
            errors.append((filename, str(e)))
            old_to_new[name] = (filename, filename)  # keep old

        if (i + 1) % 1000 == 0:
            print(f'  Converted {i + 1}/{total}...')

    print(f'\nConversion complete: {converted} converted, {skipped} skipped, {len(errors)} errors')
    if errors:
        print('Errors:')
        for f, e in errors[:10]:
            print(f'  {f}: {e}')

    # ── Update database ──────────────────────────────────

    if os.path.exists(db_path):
        print('\nUpdating database...')
        conn = sqlite3.connect(db_path)
        c = conn.cursor()
        updated = 0
        for name, (old_fn, new_fn) in old_to_new.items():
            old_path = f'assets/seal_images/{old_fn}'
            new_path = f'assets/seal_images/{new_fn}'
            c.execute(
                "UPDATE characters SET image_path = ? WHERE image_path = ?",
                (new_path, old_path),
            )
            if c.rowcount > 0:
                updated += 1
        conn.commit()
        conn.close()
        print(f'  Updated {updated} rows')
    else:
        print(f'  DB not found: {db_path}')

    # ── Update zhuanshu.json ──────────────────────────────

    if os.path.exists(json_path):
        print('Updating zhuanshu.json...')
        with open(json_path, 'r', encoding='utf-8') as f:
            data = json.load(f)

        json_updated = 0
        for ch in data.get('characters', []):
            old_path = ch.get('imagePath', '')
            if old_path.endswith('.png'):
                ch['imagePath'] = old_path[:-4] + '.webp'
                json_updated += 1

        with open(json_path, 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
        print(f'  Updated {json_updated} imagePath entries')
    else:
        print(f'  JSON not found: {json_path}')

    # ── Delete old PNG files ──────────────────────────────

    print('\nDeleting old PNG files...')
    deleted = 0
    for name, (old_fn, new_fn) in old_to_new.items():
        if old_fn == new_fn:
            continue
        old_path = os.path.join(img_dir, old_fn)
        try:
            os.remove(old_path)
            deleted += 1
        except OSError as e:
            print(f'  Failed to delete {old_fn}: {e}')

    print(f'  Deleted {deleted} PNG files')

    # ── Size comparison ───────────────────────────────────

    total_webp = sum(
        os.stat(os.path.join(img_dir, f)).st_size
        for f in os.listdir(img_dir)
        if f.endswith('.webp')
    )
    print(f'\nTotal WebP size: {total_webp / 1024 / 1024:.1f} MB')
    print('Done.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
