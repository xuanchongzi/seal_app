# 篆书临摹

一款离线跨平台 App，输入汉字后将对应的篆书图片拼接为一张长图，方便临摹参照。

## 环境要求

- [Flutter SDK](https://docs.flutter.dev/get-started/install) >= 3.1.0
- Android Studio（Android 模拟器）或 Xcode（iOS 模拟器 / 真机，仅 macOS）

## 快速开始

```bash
# 1. 进入项目目录
cd seal_app

# 2. 安装依赖
flutter pub get

# 3. 运行（连接设备或启动模拟器后）
flutter run
```

## 添加字库

### 图片文件

将篆书 PNG 图片放入 `assets/seal_images/` 目录。文件命名建议使用汉字本身：

```
assets/seal_images/龍.png
assets/seal_images/門.png
assets/seal_images/造.png
...
```

### 数据库

在 `assets/db/` 下放置 `seal_characters.db`，包含 `characters` 表：

```sql
CREATE TABLE characters (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  char_text   TEXT    NOT NULL UNIQUE,
  image_path  TEXT    NOT NULL,
  style       TEXT    DEFAULT 'default',
  char_code   TEXT    NOT NULL,
  width       INTEGER,
  height      INTEGER,
  added_date  TEXT    DEFAULT (datetime('now')),
  metadata    TEXT
);
```

示例数据：

```sql
INSERT INTO characters (char_text, image_path, char_code, width, height)
VALUES ('龍', 'assets/seal_images/龍.png', 'U+9F8D', 512, 512);
```

## 构建发布

```bash
# Android APK
flutter build apk --release

# iOS (需要 macOS + Xcode)
flutter build ios --release
```

## 技术栈

- **框架**: Flutter
- **数据库**: SQLite (sqflite)
- **图片处理**: dart:ui Canvas
- **平台**: Android 5.0+, iOS 12.0+
