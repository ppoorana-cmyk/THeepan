import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Reads text in a photo with ML Kit, on the device. The photo is written to
/// a temporary file for ML Kit and deleted straight after.
Future<String?> readImageText(Uint8List bytes) async {
  final dir = await Directory.systemTemp.createTemp('rx-');
  final file = File('${dir.path}/page.jpg');
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    await file.writeAsBytes(bytes, flush: true);
    final result = await recognizer.processImage(
      InputImage.fromFilePath(file.path),
    );
    final text = result.blocks.map((b) => b.text).join('\n').trim();
    return text.isEmpty ? null : text;
  } finally {
    await recognizer.close();
    await dir.delete(recursive: true);
  }
}
