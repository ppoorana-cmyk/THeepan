import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Saves bytes as a file the user chooses where to keep. On the web this is
/// a download; on phones and desktops it opens the system save dialog.
/// Returns false if the user cancelled.
Future<bool> saveBytes(
  String fileName,
  Uint8List bytes,
  String mimeType,
) async {
  final uri = await FilePicker.saveFile(
    fileName: fileName,
    bytes: bytes,
    mimeType: mimeType,
    dialogTitle: 'Save your export',
  );
  // The web implementation downloads and returns null.
  return uri != null || kIsWeb;
}
