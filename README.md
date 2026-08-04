# 篆书临摹（seal_app）

离线移动端「查字 → 拼字 → 临摹」工具：输入汉字，自动从内置字库匹配篆书字形图片，并拼接为适合临摹的长图。本仓库是 Flutter 实现的安卓/iOS 客户端，与桌面端（seal_desktop）功能对齐，字库由管理端（seal_admin）统一维护并导出。

## 功能特性

- 多行文本输入，实时按行/字拆分，300ms 防抖查询
- 模糊匹配：原文 / 繁体 / 简体 / 异体字，多字形时弹出变体选择
- 方格拼接：横排 / 竖排、左→右 / 右→左、白底、缺失字占位格
- 结果缩放预览、保存到相册、系统分享
- 字库浏览、详情查看与编辑
- 增量字库导入：校验、对比、自动备份、失败回滚、缺记录自动补录

## 技术栈

- Flutter（Dart >= 3.1）+ Material 3
- SQLite：`sqflite` / `sqflite_common_ffi`
- 图片拼接：`dart:ui` Canvas
- 其他：`share_plus`、`image_gallery_saver_plus`、`archive`、`file_picker`

## 环境要求与运行

- Flutter SDK >= 3.1.0
- Android Studio（安卓）或 Xcode（iOS，仅 macOS）

```bash
cd seal_app
flutter pub get
flutter run                  # 连接设备或模拟器
flutter build apk --release  # 安卓发布包
```

## 构建前准备资源

篆书图片是三个项目共用的资产，**唯一真源是 seal_admin**（`images/` + `seal_characters.db`）。`assets/seal_bundle/seal_images.zip` 由脚本从 seal_admin 生成，且已加入 `.gitignore`，构建 APK 之前必须先运行：

```powershell
# 默认从同级目录 ../seal_admin 拉取（三个仓库放在同一目录下）
powershell -ExecutionPolicy Bypass -File tools\prepare_assets.ps1

# 可选：同时同步最新字库 DB
powershell -ExecutionPolicy Bypass -File tools\prepare_assets.ps1 -SyncDb

# 源目录不在默认位置时
powershell -ExecutionPolicy Bypass -File tools\prepare_assets.ps1 -ImagesDir D:\path\to\images -SyncDb
```

运行后生成 `assets/seal_bundle/seal_images.zip`（11000+ 张灰度 WebP，约 70MB），再执行 `flutter build apk --release`。

## 目录结构

```
lib/
  main.dart                 入口：先解压图片资源，再启动应用
  app.dart                  MaterialApp（Material 3，棕色主题）
  models/character.dart     Character 模型与匹配优先级
  database/database_helper.dart   SQLite 初始化与增删改查
  services/image_loader.dart      首启解压图片 zip + 缓存
  services/image_stitcher.dart    方格拼接引擎（横/竖、LTR/RTL）
  services/import_service.dart    增量导入：校验/对比/备份/回滚
  screens/                  首页、结果页、字库列表、详情、关于
  widgets/                  字符预览行、拼接图查看器
assets/
  db/seal_characters.db     内置字库（首次启动复制到应用文档目录）
  seal_bundle/seal_images.zip  由 tools/prepare_assets.ps1 从 seal_admin 生成
tools/
  prepare_assets.ps1        构建前资源准备脚本（生成图片 zip）
```

## 字库结构

`assets/db/seal_characters.db`（SQLite，约 8300+ 条记录）：

```sql
CREATE TABLE characters (
    id          INTEGER PRIMARY KEY,
    char_text   TEXT    NOT NULL UNIQUE,
    image_path  TEXT    NOT NULL,
    simplified  TEXT    NOT NULL DEFAULT '',
    traditional TEXT    NOT NULL DEFAULT '',
    variants    TEXT    DEFAULT '[]',
    description TEXT    DEFAULT '',
    style       TEXT    DEFAULT 'default'
);
CREATE INDEX idx_char_text ON characters(char_text);
CREATE INDEX idx_simplified ON characters(simplified);
CREATE INDEX idx_traditional ON characters(traditional);
```

图片：`assets/seal_bundle/seal_images.zip` 内含 11000+ 张灰度 WebP（`000001.webp` 起），首次启动解压到应用文档目录 `seal_images/`。

## 字库更新

从管理端（seal_admin）导出增量包（zip：`manifest.json` + `seal_characters.db` + 新增图片），在应用内导入。导入流程：

1. 解压并校验 manifest 与数据库 schema
2. 与当前库对比，计算新增 / 删除 / 修改记录
3. 替换数据库前自动备份，失败时回滚
4. 新增图片缺少字符记录时自动补录

## 用户手册

详见 [USER_MANUAL.md](USER_MANUAL.md)。