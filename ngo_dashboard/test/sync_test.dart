import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/local_db.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/services/sync_service.dart';
import 'package:syntropy/core/services/volunteer_repo.dart';

Map<String, dynamic> loginAs(String id) => {
      'role': 'volunteer',
      'token': 't-$id',
      'volunteer': {'id': id, 'name': 'Rahul Verma', 'username': 'rahul'},
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  final sent = <OutboxItem>[];
  Object? failure;
  Future<void> send(OutboxItem i, List<int>? f) async {
    if (failure != null) throw failure!;
    sent.add(i);
  }

  Future<void> openDb() async {
    Hive.init(dir.path);
    await LocalDb.open();
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('syntropy');
    sent.clear();
    failure = null;
    await openDb();
    await Session.instance.signIn(loginAs('vol-04'));
  });
  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('work done offline survives an app restart and sends in order', () async {
    failure = OfflineException();
    var sync = SyncService(send: send);
    await sync.add('update', {'report_id': 'r1', 'status': 'en_route'});
    await sync.add('report', {'location': 'Camp'}, fileName: 'a.jpg', file: [1, 2, 3]);
    await sync.add('update', {'report_id': 'r1', 'status': 'on_site'});
    await sync.flush();
    expect(sync.online, isFalse);
    expect(sync.items.length, 3);

    await Hive.close(); // the phone restarts
    await openDb();
    Session.instance.restore();
    sync = SyncService(send: send);
    expect(await LocalDb.attachments.get(sync.items[1].id), [1, 2, 3]);

    failure = null;
    await sync.flush();
    expect(sent.map((i) => i.payload['status'] ?? 'report'), ['en_route', 'report', 'on_site']);
    expect(sync.items, isEmpty);
    expect(LocalDb.attachments.length, 0);
  });

  test('a refused item is kept for review and does not block the rest', () async {
    failure = ApiException('You are not assigned to this incident.', 403);
    final sync = SyncService(send: send);
    await sync.add('update', {'report_id': 'r1', 'status': 'on_site'});
    await sync.flush();
    expect(sync.items.single.error, contains('not assigned'));
    failure = null;
    await sync.add('update', {'report_id': 'r2', 'status': 'note'});
    await sync.flush();
    expect(sent.single.payload['report_id'], 'r2');
    await sync.retry(sync.items.single);
    expect(sync.items, isEmpty);
  });

  test('server errors are retried, then handed to the user', () async {
    failure = ApiException('boom', 500);
    final sync = SyncService(send: send);
    await sync.add('update', {'report_id': 'r1', 'status': 'note'});
    await sync.flush();
    expect(sync.items.single.failed, isFalse);
    for (var i = 0; i < 5; i++) {
      await sync.flush();
    }
    expect(sync.items.single.failed, isTrue);
  });

  test('an expired sign-in keeps the work and sends it after signing in', () async {
    failure = ApiException('expired', 401);
    final sync = SyncService(send: send);
    await sync.add('update', {'report_id': 'r1', 'status': 'note'});
    await sync.flush();
    expect(Session.instance.expired, isTrue);
    expect(sync.items.length, 1);
    failure = null;
    await Session.instance.signIn(loginAs('vol-04'));
    await sync.flush();
    expect(sent.length, 1);
  });

  test('on a shared phone, work is only sent by the person who did it', () async {
    failure = OfflineException();
    final sync = SyncService(send: send);
    await sync.add('update', {'report_id': 'r1', 'status': 'note'});
    await sync.flush();
    failure = null;
    await Session.instance.signIn(loginAs('vol-01'));
    await sync.flush();
    expect(sent, isEmpty);
    await Session.instance.signIn(loginAs('vol-04'));
    await sync.flush();
    expect(sent.length, 1);
  });

  test('the exported file contains everything unsent', () async {
    failure = OfflineException();
    final sync = SyncService(send: send);
    await sync.add('report', {'location': 'Camp'}, fileName: 'a.txt', file: utf8.encode('help'));
    await sync.flush();
    final b = jsonDecode(utf8.decode(await sync.exportBundle())) as Map;
    expect(b['volunteer_id'], 'vol-04');
    expect(utf8.decode(base64Decode(b['items'][0]['file']['data'] as String)), 'help');
    expect(b['items'][0]['client_id'], sync.items.single.id);
  });

  test('missions open offline and show unsent progress', () async {
    final mission = {
      'id': 'r1', 'un_cluster': 'WASH', 'location': 'Hebbal', 'status': 'deployed',
      'my_status': 'assigned', 'my_role': 'Lead', 'priority_score': 9.2,
    };
    ApiService.client = MockClient((r) async => http.Response.bytes(
        Uint8List.fromList(utf8.encode(jsonEncode(switch (r.url.path) {
          '/volunteers/vol-04' => {'id': 'vol-04', 'name': 'Rahul Verma', 'status': 'available'},
          '/volunteers/vol-04/missions' => [mission],
          '/volunteers/vol-04/nearby' => [],
          _ => {'briefing': {'actions': ['Bring chlorine']}, 'matched_volunteers': []},
        }))),
        200));
    await VolunteerRepo.refresh('vol-04');
    ApiService.client = MockClient((_) async => throw const SocketException('no signal'));
    await expectLater(VolunteerRepo.refresh('vol-04'), throwsA(isA<OfflineException>()));

    failure = OfflineException();
    final sync = SyncService(send: send);
    await sync.add('update', {'report_id': 'r1', 'status': 'en_route'});
    await sync.add('availability', {'available': false});
    final d = VolunteerRepo.cached('vol-04')!.withLocalChanges(sync.items);
    expect(d.missions.single.myStatus, 'en_route');
    expect(d.briefings['r1']!.actions, ['Bring chlorine']);
    expect(d.me.status, 'off_duty');
  });
}
