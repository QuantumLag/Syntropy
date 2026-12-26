import 'dart:convert';
import 'dart:typed_data';

import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// On-device storage: files on Android, IndexedDB in the browser.
/// Everything here survives closing the app and restarting the phone.
class LocalDb {
  static late Box<String> settings; // session, server address, report draft
  static late Box<String> cache; // last data seen from the server
  static late Box<String> outbox; // unsent work, keyed by client id
  static late LazyBox<Uint8List> attachments; // photos etc. for unsent reports

  static Future<void> init() async {
    await Hive.initFlutter('syntropy');
    await open();
  }

  static Future<void> open() async {
    settings = await Hive.openBox<String>('settings');
    cache = await Hive.openBox<String>('cache');
    outbox = await Hive.openBox<String>('outbox');
    attachments = await Hive.openLazyBox<Uint8List>('attachments');
  }

  static Map<String, dynamic>? readJson(Box<String> box, String key) {
    final raw = box.get(key);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeJson(Box<String> box, String key, Map<String, dynamic> value) =>
      box.put(key, jsonEncode(value));
}
