import 'package:flutter/foundation.dart';
import 'package:syntropy/core/services/local_db.dart';

/// Who is signed in on this device. Kept on the device so the app opens
/// straight to work, with or without a connection.
///
/// Looking at the demo doesn't sign anyone out: the real session is put aside and
/// comes back when they leave the demo.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  static const _current = 'session';
  static const _putAside = 'live_session';

  String? role; // "coordinator" | "volunteer"
  String? token;
  String workspace = 'live'; // "live" | "demo"
  Map<String, dynamic>? volunteer; // raw JSON as returned by the server
  Map<String, dynamic>? staff;

  /// The server no longer accepts our token. Unsent work is kept until sign-in.
  bool expired = false;

  bool get isSignedIn => role != null;
  bool get isVolunteer => role == 'volunteer';
  bool get isDemo => workspace == 'demo';
  bool get isAdmin => staff?['admin'] == true;
  String get volunteerId => (volunteer?['id'] ?? '').toString();
  String get username => ((volunteer ?? staff)?['username'] ?? '').toString();

  static Map<String, dynamic>? _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;

  void _use(Map<String, dynamic>? s) {
    role = s?['role'] as String?;
    token = s?['token'] as String?;
    volunteer = _map(s?['volunteer']);
    staff = _map(s?['staff']);
    // Sessions saved by older versions were all for the demo.
    workspace = s == null ? 'live' : (s['workspace'] as String?) ?? 'demo';
    if (role == 'volunteer' && volunteer == null) role = null;
    expired = false;
  }

  void restore() => _use(LocalDb.readJson(LocalDb.settings, _current));

  Future<void> signIn(Map<String, dynamic> loginResponse) async {
    final before = LocalDb.readJson(LocalDb.settings, _current);
    if (loginResponse['workspace'] == 'demo') {
      if (before != null && before['workspace'] == 'live') {
        await LocalDb.writeJson(LocalDb.settings, _putAside, before);
      }
    } else {
      await LocalDb.settings.delete(_putAside);
    }
    _use(loginResponse);
    await LocalDb.writeJson(LocalDb.settings, _current, {
      'role': role,
      'token': token,
      'workspace': workspace,
      'volunteer': volunteer,
      'staff': staff,
    });
    notifyListeners();
  }

  /// Back to the real session, or to the sign-in screen if there isn't one.
  Future<void> leaveDemo() async {
    final live = LocalDb.readJson(LocalDb.settings, _putAside);
    if (live == null) return signOut();
    await LocalDb.writeJson(LocalDb.settings, _current, live);
    await LocalDb.settings.delete(_putAside);
    _use(live);
    notifyListeners();
  }

  Future<void> signOut() async {
    if (role == 'coordinator') await LocalDb.cache.delete('dashboard:$workspace');
    _use(null);
    await LocalDb.settings.delete(_current);
    notifyListeners();
  }

  void markExpired() {
    if (expired) return;
    expired = true;
    notifyListeners();
  }
}
