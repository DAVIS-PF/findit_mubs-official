import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class StorageService {
  static const _cloudName = 'drcrmbpc8';
  static const _uploadPreset = 'findit_mubs';
  static const _uploadUrl =
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload';

  // ── Public upload methods ──────────────────────────────────────────────────

  Future<String> uploadItemImage(XFile imageFile) async {
    final bytes = await imageFile.readAsBytes();
    return _uploadBytes(bytes);
  }

  Future<String> uploadProfileImage(XFile imageFile, String userId) async {
    final bytes = await imageFile.readAsBytes();
    return _uploadBytes(bytes);
  }

  // ── Compression ────────────────────────────────────────────────────────────

  Future<Uint8List> _compress(Uint8List bytes) async {
    try {
      final result = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 1280,
        minHeight: 1280,
        quality: 70,
        format: CompressFormat.jpeg,
      );
      return (result != null && result.length < bytes.length) ? result : bytes;
    } catch (_) {
      return bytes;
    }
  }

  // ── Core upload: Cloudinary → base64 fallback ──────────────────────────────

  Future<String> _uploadBytes(Uint8List bytes) async {
    final compressed = await _compress(bytes);
    final b64 = base64Encode(compressed);

    try {
      final response = await http
          .post(
            Uri.parse(_uploadUrl),
            body: {
              'file': 'data:image/jpeg;base64,$b64',
              'upload_preset': _uploadPreset,
            },
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['secure_url'] as String;
      }
      throw Exception('Cloudinary status ${response.statusCode}');
    } catch (_) {
      // Cloudinary unavailable — store compressed image as base64 in Firestore
      if (b64.length > 900000) {
        throw Exception(
            'Image too large even after compression '
            '(${(compressed.length / 1024).toStringAsFixed(0)} KB). '
            'Please pick a smaller image.');
      }
      return 'data:image/jpeg;base64,$b64';
    }
  }

  // ── Delete ─────────────────────────────────────────────────────────────────
  // Cloudinary deletion requires a signed request (server-side).
  // For client-side we skip remote deletion; local file cleanup still runs.
  Future<void> deleteImage(String imageUrl) async {
    if (!imageUrl.startsWith('http') && !imageUrl.startsWith('data:')) {
      try {
        final file = File(imageUrl);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  // ── Save locally (kept for any future use) ─────────────────────────────────
  Future<String> _saveLocally(
    File imageFile,
    String folder,
    String fileName,
  ) async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${appDir.path}/$folder');
    if (!await dir.exists()) await dir.create(recursive: true);
    final saved = await imageFile.copy('${dir.path}/$fileName');
    return saved.path;
  }
}