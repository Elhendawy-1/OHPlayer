import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/platform/oh_platform_bridge.dart';

Future<bool> exportAudioStatsCsv({
  required String csv,
  required String fileName,
  required OHPlatformBridge bridge,
}) async {
  try {
    Directory dir;
    try {
      dir = await getTemporaryDirectory();
    } catch (_) {
      dir = Directory.systemTemp;
    }
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File(p.join(dir.path, safeName));
    await file.writeAsString(csv, encoding: utf8, flush: true);

    final res = await bridge.shareMedia(
      items: [
        {
          'contentUri': Uri.file(file.path).toString(),
          'filePath': file.path,
          'mimeType': 'text/csv',
          'displayName': safeName,
        },
      ],
      chooserTitle: safeName,
    );
    return res.success;
  } catch (_) {
    return false;
  }
}
