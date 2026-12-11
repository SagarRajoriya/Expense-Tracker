import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Opens the Android system "save file" and "open file" dialogs through a
/// native MethodChannel (implemented in `MainActivity.kt`). No storage
/// permissions are needed because the system file picker is used.
class FileService {
  const FileService();

  static const MethodChannel _channel =
      MethodChannel('com.example.expense_tracker/files');

  /// Shows the system "Save as" dialog and writes [bytes] to the chosen
  /// location. Returns false if the user cancelled.
  Future<bool> saveFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final saved = await _channel.invokeMethod<bool>('saveFile', {
      'bytes': bytes,
      'fileName': fileName,
      'mimeType': mimeType,
    });
    return saved ?? false;
  }

  /// Shows the system file picker and returns the chosen file's bytes, or
  /// null if the user cancelled.
  Future<Uint8List?> pickFile() {
    return _channel.invokeMethod<Uint8List>('pickFile');
  }
}
