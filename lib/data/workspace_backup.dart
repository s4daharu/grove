import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'work_tracker_repository.dart';

class WorkspaceBackup {
  const WorkspaceBackup._();

  static const maxBytes = 10 * 1024 * 1024;

  static String encode(WorkspaceSnapshot snapshot) {
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    completeSnapshot.validate();
    return const JsonEncoder.withIndent(
      '  ',
    ).convert(completeSnapshot.toJson());
  }

  static Uint8List bytes(WorkspaceSnapshot snapshot) {
    final bytes = Uint8List.fromList(utf8.encode(encode(snapshot)));
    if (bytes.length > maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    return bytes;
  }

  static WorkspaceSnapshot decode(String content) {
    if (utf8.encode(content).length > maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    try {
      final decoded = jsonDecode(content);
      if (decoded is! Map) {
        throw const FormatException('Backup must contain a JSON object');
      }
      return WorkspaceSnapshot.fromJson(Map<String, dynamic>.from(decoded));
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Backup contains invalid JSON');
    }
  }

  static Future<bool> saveToDevice(
    WorkspaceSnapshot snapshot, {
    String fileName = 'work_tracker_backup.json',
  }) async {
    final path = await FilePicker.platform.saveFile(
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: WorkspaceBackup.bytes(snapshot),
    );
    return path != null;
  }

  static Future<WorkspaceSnapshot?> pickFromDevice() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      allowMultiple: false,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final file = result.files.first;
    if (file.size > maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    final bytes =
        file.bytes ??
        (file.path == null
            ? throw const FormatException(
                'The selected backup could not be read',
              )
            : await file.xFile.readAsBytes());
    if (bytes.length > maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    return decode(utf8.decode(bytes));
  }
}
