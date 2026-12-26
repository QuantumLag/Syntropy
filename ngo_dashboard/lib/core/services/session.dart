import 'package:flutter/foundation.dart';
import 'package:syntropy/core/services/local_db.dart';

/// Who is signed in on this device. Kept on the device so the app opens
/// straight to work, with or without a connection.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  String? role; // "coordinator" | "volunteer"
  String? token;
  Map<String, dynamic>? volunteer; // raw JSON as returned by the server

  /// The server no longer accepts our token. Unsent work is kept until sign-in.
  bool expired = false;

  bool get isSignedIn => role != null;
  bool get isVolunteer => role == 'volunteer';
  String get volunteerId => (volunteer?['id'] ?? '').toString();

  void restore() {
    final s = LocalDb.readJson(LocalDb.settings, 'session');
    if (s == null) return;
    role = s['role'] as String?;
    token = s['token'] as String?;
    final v = s['volunteer'];
    volunteer = v is Map ? Map<String, dynamic>.from(v) : null;
    if (role == 'volunteer' && volunteer == null) role = null;
  }

  Future<void> signIn(Map<String, dynamic> loginResponse) async {
    role = loginResponse['role'] as String;
    token = loginResponse['token'] as String;
    final v = loginResponse['volunteer'];
    volunteer = v is Map ? Map<String, dynamic>.from(v) : null;
    expired = false;
    await LocalDb.writeJson(LocalDb.settings, 'session',
        {'role': role, 'token': token, 'volunteer': volunteer});
    notifyListeners();
  }

  Future<void> signOut() async {
    role = token = volunteer = null;
    expired = false;
    await LocalDb.settings.delete('session');
    notifyListeners();
  }

  void markExpired() {
    if (expired) return;
    expired = true;
    notifyListeners();
  }
}
