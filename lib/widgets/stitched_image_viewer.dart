import 'dart:typed_data';
import 'package:flutter/material.dart';

class StitchedImageViewer extends StatelessWidget {
  final Uint8List pngBytes;

  const StitchedImageViewer({super.key, required this.pngBytes});

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      minScale: 0.3,
      maxScale: 5.0,
      boundaryMargin: const EdgeInsets.all(40),
      child: Image.memory(
        pngBytes,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}
