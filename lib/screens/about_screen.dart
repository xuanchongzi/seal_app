import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('关于'),
        backgroundColor: theme.colorScheme.primaryContainer,
        foregroundColor: theme.colorScheme.onPrimaryContainer,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // App icon / title
            Icon(
              Icons.auto_awesome,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text('篆引', style: textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              'v1.0.0',
              style: textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '《说文解字篆韵谱》查字',
              style: textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),

            const SizedBox(height: 32),
            const _Divider(),

            // Credits
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('制作团队', style: textTheme.titleMedium),
            ),
            const SizedBox(height: 16),
            _creditRow('总策划', '孙晓峰', textTheme),
            _creditRow('资料收集', '王岩', textTheme),
            _creditRow('字符整理', '曹燕', textTheme),
            _creditRow('篆书校对', '高旭聪', textTheme),
            _creditRow('技术开发', '阚哲明', textTheme),

            const SizedBox(height: 32),
            const _Divider(),

            // Copyright
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('版权声明', style: textTheme.titleMedium),
            ),
            const SizedBox(height: 12),
            Text(
              '本软件及其篆书字库受《中华人民共和国著作权法》'
              '保护，未经许可不得复制、传播或用于商业用途。',
              style: textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Copyright © 2026 孙晓峰 等. All rights reserved.',
              style: textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),

            const SizedBox(height: 32),
            const _Divider(),

            // Tech info
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('技术信息', style: textTheme.titleMedium),
            ),
            const SizedBox(height: 12),
            _infoRow('开发框架', 'Flutter 3.x', textTheme),
            _infoRow('数据库', 'SQLite (sqflite)', textTheme),
            _infoRow('图片格式', 'WebP (灰度)', textTheme),
            _infoRow('字库来源', '《说文解字篆韵谱》', textTheme),

            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  Widget _creditRow(String role, String name, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              role,
              style: textTheme.bodySmall?.copyWith(
                color: Colors.grey,
              ),
            ),
          ),
          Text(name, style: textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: Colors.grey,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                color: Colors.grey.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      color: Colors.grey.shade300,
      thickness: 0.5,
    );
  }
}
