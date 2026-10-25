import 'dart:convert';
import 'dart:typed_data';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../data/work_tracker_repository.dart';
import '../data/workspace_backup.dart';

const _driveScope = 'https://www.googleapis.com/auth/drive.appdata';

class DriveBackupException implements Exception {
  const DriveBackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class DriveBackup {
  const DriveBackup({required this.id, required this.name,
    required this.savedAt, required this.size});
  final String id;
  final String name;
  final DateTime savedAt;
  final int size;
}

abstract class DriveBackupStore {
  String? get email;
  Future<String?> restoreSession();
  Future<String> connect();
  Future<void> disconnect();
  Future<List<DriveBackup>> list();
  Future<void> upload(WorkspaceSnapshot snapshot);
  Future<WorkspaceSnapshot> download(DriveBackup backup);
  Future<void> delete(DriveBackup backup);
}

/// Google Sign-In manages the session; Grove never stores OAuth credentials.
class GoogleDriveBackupService implements DriveBackupStore {
  GoogleDriveBackupService() {
    _api = DriveBackupApi(tokenProvider: _accessToken);
  }

  static const webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static bool get isConfigured => webClientId.isNotEmpty;

  final GoogleSignIn _signIn = GoogleSignIn.instance;
  GoogleSignInAccount? _account;
  // GoogleSignIn.instance is a singleton and may only be initialized once.
  static Future<void>? _sharedInitialization;
  late final DriveBackupApi _api;

  @override
  String? get email => _account?.email;

  Future<void> _initialize() {
    if (!isConfigured) {
      throw const DriveBackupException(
        'Google Drive needs a configured Google OAuth Web client ID in this build.',
      );
    }
    return _sharedInitialization ??=
        _signIn.initialize(serverClientId: webClientId);
  }

  @override
  Future<String?> restoreSession() async {
    await _initialize();
    if (_account != null) return _account!.email;
    final previousSession = _signIn.attemptLightweightAuthentication();
    if (previousSession == null) return null;
    _account = await previousSession;
    return _account?.email;
  }

  @override
  Future<String> connect() async {
    await _initialize();
    _account ??= await _signIn.authenticate();
    final client = _account!.authorizationClient;
    await client.authorizationForScopes(const [_driveScope]) ??
        await client.authorizeScopes(const [_driveScope]);
    return _account!.email;
  }

  Future<String> _accessToken() async {
    final account = _account;
    if (account == null) {
      throw const DriveBackupException('Connect a Google account first.');
    }
    final authorization = await account.authorizationClient
        .authorizationForScopes(const [_driveScope]);
    if (authorization == null) {
      throw const DriveBackupException(
        'Drive permission is missing or expired. Tap Connect again.',
      );
    }
    return authorization.accessToken;
  }

  @override
  Future<void> disconnect() async {
    await _initialize();
    await _signIn.signOut();
    _account = null;
  }

  @override
  Future<List<DriveBackup>> list() => _api.list();

  @override
  Future<void> upload(WorkspaceSnapshot snapshot) =>
      _api.upload(WorkspaceBackup.bytes(snapshot));

  @override
  Future<WorkspaceSnapshot> download(DriveBackup backup) async =>
      WorkspaceBackup.decode(utf8.decode(await _api.download(backup)));

  @override
  Future<void> delete(DriveBackup backup) => _api.delete(backup);

  void dispose() => _api.close();
}

/// HTTP code is separate from sign-in so it can be tested with a mock client.
class DriveBackupApi {
  DriveBackupApi({required Future<String> Function() tokenProvider,
      http.Client? client})
      : _tokenProvider = tokenProvider, _client = client ?? http.Client();

  static const _prefix = 'grove-backup-';
  static const _mimeType = 'application/json';
  static const _multipartLimit = 5 * 1024 * 1024;

  final Future<String> Function() _tokenProvider;
  final http.Client _client;
  void close() => _client.close();

  Future<Map<String, String>> _headers() async => {
    'Authorization': 'Bearer ${await _tokenProvider()}',
  };

  void _check(http.Response response, String action) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const DriveBackupException(
        'Google Drive access was denied. Reconnect your Google account.',
      );
    }
    throw DriveBackupException(
        '$action failed (Google Drive HTTP ${response.statusCode}).');
  }

  Map<String, dynamic> _json(http.Response response) {
    final value = jsonDecode(utf8.decode(response.bodyBytes));
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid Google Drive response');
    }
    return value;
  }

  Future<List<DriveBackup>> list() async {
    final backups = <DriveBackup>[];
    String? pageToken;
    do {
      final query = <String, String>{
        'spaces': 'appDataFolder',
        'fields': 'nextPageToken,files(id,name,modifiedTime,size)',
        'pageSize': '100',
      };
      if (pageToken != null) {
        query['pageToken'] = pageToken;
      }
      final uri = Uri.https('www.googleapis.com', '/drive/v3/files', query);
      final response = await _client.get(uri, headers: await _headers());
      _check(response, 'Listing backups');
      final data = _json(response);
      final files = data['files'];
      if (files is! List) {
        throw const FormatException('Invalid Google Drive file listing');
      }
      for (final value in files) {
        if (value is! Map) continue;
        final name = value['name'];
        final id = value['id'];
        if (name is! String || !name.startsWith(_prefix) ||
            !name.endsWith('.json') || id is! String ||
            !RegExp(r'^[A-Za-z0-9_-]+
        final date = DateTime.tryParse(value['modifiedTime']?.toString() ?? '');
        if (date == null) continue;
        backups.add(DriveBackup(id: id, name: name, savedAt: date.toLocal(),
          size: int.tryParse(value['size']?.toString() ?? '') ?? 0));
      }
      pageToken = data['nextPageToken'] as String?;
    } while (pageToken != null && pageToken.isNotEmpty);
    backups.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return backups;
  }

  Future<void> upload(Uint8List bytes) async {
    if (bytes.length > WorkspaceBackup.maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    final timestamp = DateTime.now().toUtc()
        .toIso8601String().replaceAll(':', '-');
    final metadata = <String, dynamic>{
      'name': '$_prefix$timestamp.json',
      'mimeType': _mimeType,
      'parents': ['appDataFolder'],
    };
    if (bytes.length <= _multipartLimit) {
      await _multipartUpload(metadata, bytes);
    } else {
      await _resumableUpload(metadata, bytes);
    }
  }

  Future<void> _multipartUpload(Map<String, dynamic> metadata,
      Uint8List bytes) async {
    final boundary = 'grove_${DateTime.now().microsecondsSinceEpoch}';
    final body = BytesBuilder(copy: false)
      ..add(utf8.encode('--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '${jsonEncode(metadata)}\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n'))
      ..add(bytes)
      ..add(utf8.encode('\r\n--$boundary--\r\n'));
    final response = await _client.post(
      Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
        'uploadType': 'multipart', 'fields': 'id',
      }),
      headers: {...await _headers(),
        'Content-Type': 'multipart/related; boundary=$boundary'},
      body: body.takeBytes(),
    );
    _check(response, 'Uploading backup');
    if (_json(response)['id'] is! String) {
      throw const FormatException('Drive did not confirm the new backup');
    }
  }

  Future<void> _resumableUpload(Map<String, dynamic> metadata,
      Uint8List bytes) async {
    final start = await _client.post(
      Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
        'uploadType': 'resumable', 'fields': 'id',
      }),
      headers: {...await _headers(),
        'Content-Type': 'application/json; charset=UTF-8',
        'X-Upload-Content-Type': _mimeType,
        'X-Upload-Content-Length': '${bytes.length}'},
      body: jsonEncode(metadata),
    );
    _check(start, 'Starting backup upload');
    final location = Uri.tryParse(start.headers['location'] ?? '');
    if (location == null || location.scheme != 'https' ||
        !(location.host == 'www.googleapis.com' ||
          location.host.endsWith('.googleapis.com'))) {
      throw const FormatException('Invalid Drive upload location');
    }
    final response = await _client.put(location,
        headers: {...await _headers(), 'Content-Type': _mimeType},
        body: bytes);
    _check(response, 'Uploading backup');
    if (_json(response)['id'] is! String) {
      throw const FormatException('Drive did not confirm the new backup');
    }
  }

  Uri _fileUri(DriveBackup backup, {bool download = false}) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(backup.id)) {
      throw const FormatException('Invalid Drive backup identifier');
    }
    return Uri.https('www.googleapis.com', '/drive/v3/files/${backup.id}',
        download ? {'alt': 'media'} : null);
  }

  Future<Uint8List> download(DriveBackup backup) async {
    if (backup.size > WorkspaceBackup.maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    final response = await _client.get(_fileUri(backup, download: true),
        headers: await _headers());
    _check(response, 'Downloading backup');
    if (response.bodyBytes.length > WorkspaceBackup.maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    return response.bodyBytes;
  }

  Future<void> delete(DriveBackup backup) async {
    final response = await _client.delete(_fileUri(backup),
        headers: await _headers());
    _check(response, 'Deleting backup');
  }
}
).hasMatch(id)) {
          continue;
        }
        final date = DateTime.tryParse(value['modifiedTime']?.toString() ?? '');
        if (date == null) continue;
        backups.add(DriveBackup(id: id, name: name, savedAt: date.toLocal(),
          size: int.tryParse(value['size']?.toString() ?? '') ?? 0));
      }
      pageToken = data['nextPageToken'] as String?;
    } while (pageToken != null && pageToken.isNotEmpty);
    backups.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return backups;
  }

  Future<void> upload(Uint8List bytes) async {
    if (bytes.length > WorkspaceBackup.maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    final timestamp = DateTime.now().toUtc()
        .toIso8601String().replaceAll(':', '-');
    final metadata = <String, dynamic>{
      'name': '$_prefix$timestamp.json',
      'mimeType': _mimeType,
      'parents': ['appDataFolder'],
    };
    if (bytes.length <= _multipartLimit) {
      await _multipartUpload(metadata, bytes);
    } else {
      await _resumableUpload(metadata, bytes);
    }
  }

  Future<void> _multipartUpload(Map<String, dynamic> metadata,
      Uint8List bytes) async {
    final boundary = 'grove_${DateTime.now().microsecondsSinceEpoch}';
    final body = BytesBuilder(copy: false)
      ..add(utf8.encode('--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '${jsonEncode(metadata)}\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n'))
      ..add(bytes)
      ..add(utf8.encode('\r\n--$boundary--\r\n'));
    final response = await _client.post(
      Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
        'uploadType': 'multipart', 'fields': 'id',
      }),
      headers: {...await _headers(),
        'Content-Type': 'multipart/related; boundary=$boundary'},
      body: body.takeBytes(),
    );
    _check(response, 'Uploading backup');
    if (_json(response)['id'] is! String) {
      throw const FormatException('Drive did not confirm the new backup');
    }
  }

  Future<void> _resumableUpload(Map<String, dynamic> metadata,
      Uint8List bytes) async {
    final start = await _client.post(
      Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
        'uploadType': 'resumable', 'fields': 'id',
      }),
      headers: {...await _headers(),
        'Content-Type': 'application/json; charset=UTF-8',
        'X-Upload-Content-Type': _mimeType,
        'X-Upload-Content-Length': '${bytes.length}'},
      body: jsonEncode(metadata),
    );
    _check(start, 'Starting backup upload');
    final location = Uri.tryParse(start.headers['location'] ?? '');
    if (location == null || location.scheme != 'https' ||
        !(location.host == 'www.googleapis.com' ||
          location.host.endsWith('.googleapis.com'))) {
      throw const FormatException('Invalid Drive upload location');
    }
    final response = await _client.put(location,
        headers: {...await _headers(), 'Content-Type': _mimeType},
        body: bytes);
    _check(response, 'Uploading backup');
    if (_json(response)['id'] is! String) {
      throw const FormatException('Drive did not confirm the new backup');
    }
  }

  Uri _fileUri(DriveBackup backup, {bool download = false}) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(backup.id)) {
      throw const FormatException('Invalid Drive backup identifier');
    }
    return Uri.https('www.googleapis.com', '/drive/v3/files/${backup.id}',
        download ? {'alt': 'media'} : null);
  }

  Future<Uint8List> download(DriveBackup backup) async {
    if (backup.size > WorkspaceBackup.maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    final response = await _client.get(_fileUri(backup, download: true),
        headers: await _headers());
    _check(response, 'Downloading backup');
    if (response.bodyBytes.length > WorkspaceBackup.maxBytes) {
      throw const FormatException('Backup file is too large');
    }
    return response.bodyBytes;
  }

  Future<void> delete(DriveBackup backup) async {
    final response = await _client.delete(_fileUri(backup),
        headers: await _headers());
    _check(response, 'Deleting backup');
  }
}
