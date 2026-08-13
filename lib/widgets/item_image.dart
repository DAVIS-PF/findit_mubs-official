import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

class ItemImage extends StatelessWidget {
  final String imageUrl;
  final double? height;
  final double? width;
  final BoxFit fit;

  const ItemImage({
    super.key,
    required this.imageUrl,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
  });

  bool get _isBase64 => imageUrl.startsWith('data:image');
  bool get _isLocalPath =>
      !imageUrl.startsWith('http') && !_isBase64;

  @override
  Widget build(BuildContext context) {
    // Base64 data URL — decode and render with Image.memory
    if (_isBase64) {
      try {
        final base64Str = imageUrl.split(',').last;
        final Uint8List bytes = base64Decode(base64Str);
        return Image.memory(
          bytes,
          height: height,
          width: width ?? double.infinity,
          fit: fit,
          errorBuilder: (context, error, stackTrace) => _placeholder(),
        );
      } catch (_) {
        return _placeholder();
      }
    }

    // Local paths are not accessible on web — show placeholder
    if (_isLocalPath) {
      if (kIsWeb) return _placeholder();
      return Image.file(
        File(imageUrl),
        height: height,
        width: width ?? double.infinity,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    }
    return Image.network(
      imageUrl,
      height: height,
      width: width ?? double.infinity,
      fit: fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _loading();
      },
      errorBuilder: (context, error, stackTrace) => _placeholder(),
    );
  }

  Widget _loading() {
    return Container(
      height: height,
      width: width,
      color: Colors.grey[200],
      child: const Center(
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      height: height,
      width: width,
      color: Colors.grey[200],
      child: const Icon(Icons.image, color: Colors.grey, size: 48),
    );
  }
}
