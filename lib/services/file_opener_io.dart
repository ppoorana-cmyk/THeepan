import 'dart:typed_data';

import 'package:url_launcher/url_launcher.dart';

import '../demo.dart';

Future<void> openAttachment({
  required Future<Uint8List?> Function() loadBytes,
  required Future<String> Function() loadUrl,
  required String contentType,
}) async {
  if (kDemoMode) {
    throw UnsupportedError(
      'Opening files in demo mode works in the web version only.',
    );
  }
  final url = await loadUrl();
  final ok = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  );
  if (!ok) throw StateError('No app could open the file.');
}
