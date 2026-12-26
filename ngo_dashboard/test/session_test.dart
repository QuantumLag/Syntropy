import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/local_db.dart';
import 'package:syntropy/core/services/session.dart';

Map<String, dynamic> staff(String workspace) => {
      'role': 'coordinator',
      'token': 't-$workspace',
      'workspace': workspace,
      'staff': {'id': 's1', 'name': 'Anita', 'username': 'anita', 'admin': workspace == 'live'},
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  final s = Session.instance;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('syntropy');
    Hive.init(dir.path);
    await LocalDb.open();
  });
  tearDown(() async {
    await s.signOut();
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('the demo leaves the real session untouched, also after a restart', () async {
    await s.signIn(staff('live'));
    await s.signIn(staff('demo'));
    expect([s.isDemo, s.isAdmin, s.token], [true, false, 't-demo']);
    s.restore();
    expect(s.isDemo, isTrue);
    await s.leaveDemo();
    expect([s.isDemo, s.isAdmin, s.token], [false, true, 't-live']);
  });

  test('leaving a demo opened from the sign-in screen goes back there', () async {
    await s.signIn(staff('demo'));
    await s.leaveDemo();
    expect(s.isSignedIn, isFalse);
  });

  test('signing out for real leaves nothing to come back to', () async {
    await s.signIn(staff('live'));
    await LocalDb.writeJson(LocalDb.cache, 'dashboard:live', {'reports': []});
    await s.signOut();
    expect(LocalDb.cache.get('dashboard:live'), isNull);
    await s.signIn(staff('demo'));
    await s.leaveDemo();
    expect(s.isSignedIn, isFalse);
  });

  test('a refusal meant for the previous session does not expire this one', () async {
    final reply = Completer<http.Response>();
    ApiService.client = MockClient((_) => reply.future);
    await s.signIn(staff('demo'));
    final late = ApiService.getJson('/reports');
    await s.signIn(staff('live'));
    reply.complete(http.Response('{"detail":"no"}', 401));
    await expectLater(late, throwsA(isA<ApiException>()));
    expect(s.expired, isFalse);
  });
}
