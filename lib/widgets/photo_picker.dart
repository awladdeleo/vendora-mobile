import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/utils.dart';

/// Photos picked from the phone, as small tiles with an Add tile at the end.
/// Pictures are made smaller here: the server takes up to 4 MB each.
class PhotoPicker extends StatelessWidget {
  final List<Uint8List> photos;
  final ValueChanged<List<Uint8List>> onChanged;
  final int max;
  const PhotoPicker({
    super.key,
    required this.photos,
    required this.onChanged,
    this.max = 5,
  });

  static const _size = 72.0;

  Future<void> _add(BuildContext context) async {
    final room = max - photos.length;
    try {
      final picked = await ImagePicker().pickMultiImage(
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 85,
      );
      final bytes = [for (final f in picked.take(room)) await f.readAsBytes()];
      onChanged([...photos, ...bytes]);
      if (picked.length > room && context.mounted) {
        context.snack('You can add up to $max photos');
      }
    } catch (_) {
      if (context.mounted) context.snack('Could not open your photos', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, bytes) in photos.indexed)
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.memory(
                bytes,
                width: _size,
                height: _size,
                cacheWidth: 220,
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: 'Remove photo ${i + 1}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged([...photos]..removeAt(i)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 3, 3, 12),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      if (photos.length < max)
        InkWell(
          onTap: () => _add(context),
          borderRadius: BorderRadius.circular(4),
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              color: context.cs.primary.withValues(alpha: 0.05),
              border: Border.all(color: context.cs.primary.withValues(alpha: 0.35)),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.photo_camera_outlined, size: 24, color: context.cs.primary),
                const SizedBox(height: 2),
                Text(
                  'Add',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.cs.primary),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}
