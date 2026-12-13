import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<void> openAttachment({
  required Future<Uint8List?> Function() loadBytes,
  required Future<String> Function() loadUrl,
  required String contentType,
}) async {
  // Open the tab now, while still inside the user's tap.
  final tab = web.window.open('', '_blank');
  try {
    final bytes = await loadBytes();
    if (bytes == null) throw StateError('The file is empty or missing.');
    final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: contentType),
    );
    final url = web.URL.createObjectURL(blob);
    if (tab != null) {
      tab.location.href = url;
    } else {
      web.window.open(url, '_blank');
    }
  } catch (_) {
    tab?.close();
    rethrow;
  }
}
