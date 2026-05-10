import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import '../widgets/stitched_image_viewer.dart';

class ResultScreen extends StatelessWidget {
  final Uint8List pngBytes;
  final List<String> missingChars;
  final int totalChars;

  const ResultScreen({
    super.key,
    required this.pngBytes,
    required this.missingChars,
    required this.totalChars,
  });

  Future<void> _saveToGallery(BuildContext context) async {
    try {
      final result = await ImageGallerySaverPlus.saveImage(
        pngBytes,
        quality: 100,
        name: 'zhuanshu_${DateTime.now().millisecondsSinceEpoch}',
      );
      if (context.mounted) {
        final success = result != null && result['isSuccess'] == true;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? '已保存到相册' : '保存失败'),
            backgroundColor: success ? Colors.green : Colors.red,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败: $e')),
        );
      }
    }
  }

  Future<void> _share(BuildContext context) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/zhuanshu_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(pngBytes);
      await Share.shareXFiles([XFile(file.path)], text: '篆书临摹');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('分享失败: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('拼接结果'),
        backgroundColor: theme.colorScheme.primaryContainer,
        foregroundColor: theme.colorScheme.onPrimaryContainer,
        actions: [
          IconButton(
            icon: const Icon(Icons.save_alt),
            tooltip: '保存到相册',
            onPressed: () => _saveToGallery(context),
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: '分享',
            onPressed: () => _share(context),
          ),
        ],
      ),
      body: Column(
        children: [
          if (missingChars.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: theme.colorScheme.errorContainer,
              child: Text(
                '未找到 ${missingChars.length}/$totalChars 个字: ${missingChars.join("、")}',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          Expanded(
            child: StitchedImageViewer(pngBytes: pngBytes),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.edit),
                label: const Text('重新输入'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
