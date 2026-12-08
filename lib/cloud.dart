import 'package:supabase_flutter/supabase_flutter.dart';

import 'brand.dart';

/// The account path for the save file.
///
/// Guest play never touches this: nothing is created and nothing leaves the
/// device until someone signs in from the Profile page. Every method here is
/// safe to call while signed out - they do nothing.
class Cloud {
  Cloud._();

  static final Cloud instance = Cloud._();

  static bool _started = false;

  /// False when the SDK could not start (no network at launch). The game still
  /// plays as a guest, and the Profile page says so instead of failing.
  static bool get ready => _started;

  static Future<void> init() async {
    try {
      await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
      _started = true;
    } catch (_) {
      _started = false;
    }
  }

  SupabaseClient get _db => Supabase.instance.client;

  User? get user => _started ? _db.auth.currentUser : null;
  bool get signedIn => user != null;
  String get email => user?.email ?? '';
  String? get userId => user?.id;

  Future<void> signIn(String mail, String password) async {
    await _db.auth.signInWithPassword(email: mail.trim(), password: password);
  }

  /// Creates the account. Returns true when Supabase wants the address
  /// confirmed by email before the account can be used.
  Future<bool> signUp(String mail, String password) async {
    final res = await _db.auth.signUp(email: mail.trim(), password: password);
    return res.session == null;
  }

  Future<void> signOut() async {
    await _db.auth.signOut();
  }

  /// The player's cloud row, or null when they have never saved from an account.
  Future<Map<String, dynamic>?> pull() async {
    final id = userId;
    if (id == null) return null;
    final row = await _db.from('saves').select('data').eq('user_id', id).maybeSingle();
    if (row == null) return null;
    final data = row['data'];
    return data is Map ? Map<String, dynamic>.from(data) : null;
  }

  Future<void> push(Map<String, dynamic> data) async {
    final id = userId;
    if (id == null) return;
    await _db.from('saves').upsert({
      'user_id': id,
      'data': data,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Fire and forget: a flaky network must never block a save.
  void pushQuietly(Map<String, dynamic> data) {
    if (!signedIn) return;
    _pushSafely(data);
  }

  Future<void> _pushSafely(Map<String, dynamic> data) async {
    try {
      await push(data);
    } catch (_) {
      // The local save is already written; the next save tries again.
    }
  }
}
