import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';

class CameraEvidenceService {
  CameraEvidenceService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Captures a compressed camera photo and deletes the temporary local file immediately
  /// after reading bytes to prevent lingering sensitive images on device storage.
  Future<String?> captureCompressedPhotoDataUri({
    int maxWidth = 1280,
    int imageQuality = 75,
  }) async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: maxWidth.toDouble(),
      imageQuality: imageQuality,
    );
    if (file == null) return null;

    try {
      final List<int> bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final String encoded = base64Encode(bytes);
      return 'data:image/jpeg;base64,$encoded';
    } finally {
      try {
        final File tempFile = File(file.path);
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {
        // Best-effort temp cleanup.
      }
    }
  }
}
