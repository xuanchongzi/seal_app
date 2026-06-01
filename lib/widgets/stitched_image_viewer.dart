import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class StitchedImageViewer extends StatefulWidget {
  final Uint8List pngBytes;

  const StitchedImageViewer({super.key, required this.pngBytes});

  @override
  State<StitchedImageViewer> createState() => _StitchedImageViewerState();
}

class _StitchedImageViewerState extends State<StitchedImageViewer> {
  Size? _imageSize;
  final TransformationController _transform = TransformationController();
  bool _transformSet = false;

  @override
  void initState() {
    super.initState();
    _decodeSize();
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _decodeSize() async {
    final codec = await ui.instantiateImageCodec(widget.pngBytes);
    final frame = await codec.getNextFrame();
    final w = frame.image.width.toDouble();
    final h = frame.image.height.toDouble();
    frame.image.dispose();
    codec.dispose();
    if (mounted) setState(() => _imageSize = Size(w, h));
  }

  void _tryFitToViewport(Size viewport) {
    if (_transformSet || _imageSize == null) return;
    _transformSet = true;
    final fitScale = (viewport.width / _imageSize!.width)
        .clamp(0.0, viewport.height / _imageSize!.height);
    final tx = (viewport.width - _imageSize!.width * fitScale) / 2;
    final ty = (viewport.height - _imageSize!.height * fitScale) / 2;
    _transform.value = Matrix4.identity()
      ..translate(tx, ty)
      ..scale(fitScale);
  }

  @override
  Widget build(BuildContext context) {
    if (_imageSize == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        _tryFitToViewport(Size(constraints.maxWidth, constraints.maxHeight));

        return InteractiveViewer(
          transformationController: _transform,
          minScale: 0.3,
          maxScale: 5.0,
          constrained: false,
          boundaryMargin: const EdgeInsets.all(100000),
          child: SizedBox(
            width: _imageSize!.width,
            height: _imageSize!.height,
            child: Image.memory(
              widget.pngBytes,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
            ),
          ),
        );
      },
    );
  }
}
