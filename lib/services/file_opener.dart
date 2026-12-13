import 'dart:typed_data';

import 'file_opener_io.dart'
    if (dart.library.js_interop) 'file_opener_web.dart'
    as impl;

/// Opens an uploaded file for viewing.
///
/// On the web the app reads the file itself and shows it in a new tab, so it
/// works in demo mode and no shareable download link is created. On phones
/// it opens the storage download link in the system viewer.
///
/// Call it straight from a tap handler: on the web the new tab must be opened
/// before any waiting, or the browser's pop-up blocker stops it.
Future<void> openAttachment({
  required Future<Uint8List?> Function() loadBytes,
  required Future<String> Function() loadUrl,
  required String contentType,
}) => impl.openAttachment(
  loadBytes: loadBytes,
  loadUrl: loadUrl,
  contentType: contentType,
);
