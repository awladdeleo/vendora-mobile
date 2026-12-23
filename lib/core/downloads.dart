import 'package:flutter/services.dart';

const _channel = MethodChannel('vendora/files');

/// Saves a file in the phone's Downloads and opens it. Returns false when
/// this platform can't (only Android can, so far).
Future<bool> saveToDownloads(String name, Uint8List bytes, {String mime = 'application/pdf'}) async {
  try {
    await _channel.invokeMethod<void>('saveDownload', {'name': name, 'bytes': bytes, 'mime': mime});
    return true;
  } on MissingPluginException {
    return false;
  }
}
