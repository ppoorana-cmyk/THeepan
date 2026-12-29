import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import 'image_text_stub.dart'
    if (dart.library.io) 'image_text_io.dart'
    as image_text;

/// Reads the text of an uploaded file on the device. Nothing is sent to a
/// server: PDFs are read with PDFium and photos with on-device text
/// recognition (Android and iOS only).
abstract class DocumentTextReader {
  /// Whether this file type can be read here.
  bool canRead(String contentType);

  /// The file's text, or null if none could be read.
  Future<String?> readText(Uint8List bytes, String contentType);
}

class DeviceTextReader implements DocumentTextReader {
  const DeviceTextReader();

  static bool get _photosSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  bool canRead(String contentType) =>
      contentType == 'application/pdf' ||
      (contentType.startsWith('image/') && _photosSupported);

  @override
  Future<String?> readText(Uint8List bytes, String contentType) async {
    if (contentType == 'application/pdf') return readPdfText(bytes);
    if (contentType.startsWith('image/') && _photosSupported) {
      return image_text.readImageText(bytes);
    }
    return null;
  }
}

/// All pages' text, in reading order.
Future<String?> readPdfText(Uint8List bytes) async {
  final doc = await PdfDocument.openData(bytes);
  try {
    final out = StringBuffer();
    for (final page in doc.pages) {
      final t = await page.loadText();
      if (t != null) out.writeln(t.fullText);
    }
    final s = out.toString().trim();
    return s.isEmpty ? null : s;
  } finally {
    await doc.dispose();
  }
}
