import 'package:flutter/material.dart';

class PixelImage extends StatelessWidget {
  const PixelImage({
    this.size = 48,
    this.color,
    super.key,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Icon(
        Icons.image_outlined,
        size: size * 0.6,
        color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
