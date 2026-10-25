import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:work_tracker/services/google_drive_backup_service.dart';

void main() {
  DriveBackupApi api(MockClient client) =>
      DriveBackupApi(client: client, tokenProvider: () async => 'test-token');

  final backup = DriveBackup(
    id: 'valid_id-123',
    name: 'grove-backup-2026-10-26.json',
    savedAt: DateTime.utc(2026, 10, 26),
    size: 50,
  );

  test('lists app-data files across pages and ignores unrelated files', () async {
    var calls = 0;
    final store = api(MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer test-token');
      expect(request.url.queryParameters['spaces'], 'appDataFolder');
      calls++;
      if (calls == 1) {
        expect(request.url.queryParameters.containsKey('pageToken'), false);
        return http.Response(jsonEncode({
          'nextPageToken': 'second',
          'files': [
            {
              'id': 'older',
              'name': 'grove-backup-older.json',
              'modifiedTime': '2026-10-25T08:00:00Z',
              'size': '400',
            },
            {
              'id': 'other',
              'name': 'unrelated.json',
              'modifiedTime': '2026-10-26T09:00:00Z',
            },
          ]
        }), 200);
      }
      expect(request.url.queryParameters['pageToken'], 'second');
      return http.Response(jsonEncode({
        'files': [{
          'id': 'newer',
          'name': 'grove-backup-newer.json',
          'modifiedTime': '2026-10-26T08:00:00Z',
          'size': '99',
        }]
      }), 200);
    }));
    final backups = await store.list();
    expect(calls, 2);
    expect(backups.map((file) => file.id), ['newer', 'older']);
    expect(backups.first.size, 99);
    store.close();
  });

  test('small backups use multipart upload with appDataFolder metadata', () async {
    final store = api(MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.queryParameters['uploadType'], 'multipart');
      expect(request.headers['content-type'], contains('multipart/related'));
      expect(request.body, contains('"parents":["appDataFolder"]'));
      expect(request.body, contains('"mimeType":"application/json"'));
      expect(request.body, contains('{"version":7}'));
      return http.Response('{"id":"created"}', 200);
    }));
    await store.upload(Uint8List.fromList(utf8.encode('{"version":7}')));
    store.close();
  });

  test('large backups use resumable upload instead of multipart', () async {
    final bytes = Uint8List(5 * 1024 * 1024 + 1);
    var stage = 0;
    final store = api(MockClient((request) async {
      if (stage++ == 0) {
        expect(request.method, 'POST');
        expect(request.url.queryParameters['uploadType'], 'resumable');
        expect(request.headers['x-upload-content-length'], '${bytes.length}');
        return http.Response('', 200, headers: {
          'location': 'https://www.googleapis.com/upload/drive/v3/files?upload_id=abc',
        });
      }
      expect(request.method, 'PUT');
      expect(request.bodyBytes.length, bytes.length);
      return http.Response('{"id":"created"}', 200);
    }));
    await store.upload(bytes);
    expect(stage, 2);
    store.close();
  });

  test('rejects external resumable upload locations', () async {
    final store = api(MockClient((_) async =>
      http.Response('', 200, headers: {
        'location': 'https://example.com/steal-token',
      })));
    await expectLater(
      store.upload(Uint8List(5 * 1024 * 1024 + 1)),
      throwsFormatException,
    );
    store.close();
  });

  test('downloads snapshots from Drive files API', () async {
    final store = api(MockClient((request) async {
      expect(request.url.path, '/drive/v3/files/valid_id-123');
      expect(request.url.queryParameters['alt'], 'media');
      return http.Response('{"version":7}', 200);
    }));
    expect(utf8.decode(await store.download(backup)), '{"version":7}');
    store.close();
  });

  test('rejects oversized downloads and invalid identifiers', () async {
    final store = api(MockClient((_) async {
      fail('Network should not be called for invalid metadata');
    }));
    await expectLater(store.download(DriveBackup(
      id: 'huge',
      name: 'grove-backup-huge.json',
      savedAt: DateTime.now(),
      size: 10 * 1024 * 1024 + 1,
    )), throwsFormatException);
    await expectLater(store.download(DriveBackup(
      id: '../other',
      name: backup.name,
      savedAt: backup.savedAt,
      size: 100,
    )), throwsFormatException);
    store.close();
  });

  test('delete is targeted at the selected app backup', () async {
    final store = api(MockClient((request) async {
      expect(request.method, 'DELETE');
      expect(request.url.path, '/drive/v3/files/valid_id-123');
      return http.Response('', 204);
    }));
    await store.delete(backup);
    store.close();
  });

  test('auth failures are actionable', () async {
    final store = api(MockClient((_) async => http.Response('', 401)));
    await expectLater(store.list(),
      throwsA(isA<DriveBackupException>()
        .having((error) => error.message, 'message', contains('Reconnect'))));
    store.close();
  });
}
