import 'package:flutter/material.dart';

import '../../widgets/common.dart';

class ImageViewerScreen extends StatefulWidget {
  final List<String> images;
  final int initial;
  const ImageViewerScreen({super.key, required this.images, this.initial = 0});
  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  late int _i = widget.initial;
  late final _ctrl = PageController(initialPage: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(
        '${_i + 1} / ${widget.images.length}',
        style: const TextStyle(color: Colors.white),
      ),
    ),
    body: PageView.builder(
      controller: _ctrl,
      itemCount: widget.images.length,
      onPageChanged: (i) => setState(() => _i = i),
      itemBuilder: (_, i) => InteractiveViewer(
        maxScale: 4,
        child: Center(
          child: AppImage(
            widget.images[i],
            fit: BoxFit.contain,
            background: Colors.black,
            fullRes: true,
          ),
        ),
      ),
    ),
  );
}
