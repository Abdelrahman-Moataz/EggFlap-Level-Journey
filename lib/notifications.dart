import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The phone's own reminder clock.
///
/// Two reminders live here, and both are scheduled by the device itself, not
/// pushed from a server: they fire with the app closed, they cost nothing, and
/// nothing about them needs an account or a network.
///
///  * The daily challenge nudge, every evening at a time he picks.
///  * The come-back nudge, three days after the last time he opened or played.
///    Every launch and every finished run pushes it three days out again, so
///    it can only fire when he has really been away.
///
/// Nothing is ever scheduled between 22:00 and 08:00: a reminder that lands at
/// 3am is the fastest way to get the permission switched off for good.
///
/// The Android app is the only place this does anything. The web build has no
/// notification surface here, so every call returns without doing anything
/// there, and the game is unchanged on the browser.
class Notify {
  Notify._();
  static final Notify instance = Notify._();

  /// Evening player: the day's run is a wind-down, not a morning alarm.
  static const int defaultHour = 20;
  static const int defaultMinute = 0;

  /// Quiet hours, 24h local. Nothing is allowed to fire inside them.
  static const int quietFrom = 22; // 10 PM
  static const int quietTo = 8; // 8 AM

  /// How long he has to be away before the come-back nudge, and the hour it
  /// would like to land on.
  static const int awayDays = 3;
  static const int awayHour = 19;

  static const int _dailyId = 1101;
  static const int _awayId = 1102;

  static const _kDailyOn = 'notify.daily';
  static const _kHour = 'notify.hour';
  static const _kMinute = 'notify.minute';
  static const _kAwayOn = 'notify.away';
  static const _kAsked = 'notify.asked';
  static const _kPlayed = 'notify.played';

  bool dailyOn = true;
  int hour = defaultHour;
  int minute = defaultMinute;
  bool awayOn = true;

  /// The in-app explanation has been shown once. It is not shown again, whether
  /// he said yes or no: a game that keeps asking is a game he turns off.
  bool asked = false;

  /// A run has been finished since the update that brought reminders. That is
  /// the moment the sheet is allowed to appear: after he has played, never on
  /// a cold start.
  bool playedSince = false;

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  bool _ready = false;
  bool _init = false;

  /// Only the Android app has a notification surface.
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get ready => _ready;

  /// "8:00 PM" for the sheet and the profile row.
  String get timeLabel => formatTime(hour, minute);

  static String formatTime(int h, int m) {
    final suffix = h < 12 ? 'AM' : 'PM';
    var hh = h % 12;
    if (hh == 0) hh = 12;
    final mm = m.toString().padLeft(2, '0');
    return '$hh:$mm $suffix';
  }

  /// A time that would land inside quiet hours is moved to 9 AM, the first
  /// civilised slot after them.
  static DateTime outOfQuietHours(DateTime t) {
    if (t.hour < quietFrom && t.hour >= quietTo) return t;
    var at = DateTime(t.year, t.month, t.day, 9);
    if (!at.isAfter(t)) at = at.add(const Duration(days: 1));
    return at;
  }

  /// Read the stored choices. Called once at start, before the first frame.
  Future<void> load() async {
    if (!supported) {
      _ready = false;
      return;
    }
    try {
      final p = await SharedPreferences.getInstance();
      dailyOn = p.getBool(_kDailyOn) ?? true;
      hour = p.getInt(_kHour) ?? defaultHour;
      minute = p.getInt(_kMinute) ?? defaultMinute;
      awayOn = p.getBool(_kAwayOn) ?? true;
      asked = p.getBool(_kAsked) ?? false;
      playedSince = p.getBool(_kPlayed) ?? false;
    } catch (_) {
      // No prefs on this device: the defaults are already the right answer.
    }
    _ready = true;
  }

  Future<void> _write() async {
    if (!supported) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kDailyOn, dailyOn);
      await p.setInt(_kHour, hour);
      await p.setInt(_kMinute, minute);
      await p.setBool(_kAwayOn, awayOn);
      await p.setBool(_kAsked, asked);
      await p.setBool(_kPlayed, playedSince);
    } catch (_) {
      // Losing a preference is not worth failing a run over.
    }
  }

  /// The plugin, the timezone database and the phone's own zone, once.
  Future<bool> _ensureInit() async {
    if (!supported) return false;
    if (_init) return true;
    try {
      tzdata.initializeTimeZones();
      try {
        final zone = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zone.identifier));
      } catch (_) {
        // A zone name the database does not know. The device's current offset
        // still puts the reminder at the right hour today.
        final offset = DateTime.now().timeZoneOffset;
        tz.setLocalLocation(tz.Location(
          'device',
          const [-62135596800000], // year 1: every date we care about maps here
          const [0],
          [tz.TimeZone(offset, isDst: false, abbreviation: 'local')],
        ));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notify'),
        ),
      );
      _init = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Whether Android is currently allowing this app to post anything.
  Future<bool> permissionGranted() async {
    if (!await _ensureInit()) return false;
    try {
      return await _android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// The Android 13+ runtime prompt. Returns whether we ended up allowed.
  Future<bool> requestPermission() async {
    if (!await _ensureInit()) return false;
    final a = _android;
    if (a == null) return false;
    try {
      if (await a.areNotificationsEnabled() == true) return true;
      final granted = await a.requestNotificationsPermission();
      if (granted == true) return true;
      return await a.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Where he goes when Android itself is holding the switch.
  Future<void> openSystemSettings() async {
    if (!await _ensureInit()) return;
    try {
      await _android?.openAppNotificationSettings();
    } catch (_) {
      // Nothing to open on this device; the sheet still says where to look.
    }
  }

  /// Called at start and after every finished run: cancel what is pending and
  /// lay the two reminders out again from now.
  Future<void> refresh({required bool playedToday}) async {
    if (!supported) return;
    if (!await _ensureInit()) return;
    try {
      await _plugin.cancel(id: _dailyId);
      await _plugin.cancel(id: _awayId);
      if (!await permissionGranted()) return;
      if (dailyOn) await _scheduleDaily(playedToday: playedToday);
      if (awayOn) await _scheduleAway();
    } catch (_) {
      // A phone that refuses to schedule leaves the game exactly as it was.
    }
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'eggquest_reminders',
      'EggQuest reminders',
      channelDescription: 'The daily challenge, and a nudge if you have been away.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      category: AndroidNotificationCategory.reminder,
    ),
  );

  Future<void> _scheduleDaily({required bool playedToday}) async {
    final now = DateTime.now();
    var at = DateTime(now.year, now.month, now.day, hour, minute);
    // Already played today's, or the hour has gone: start from tomorrow. The
    // time-matching repeat takes it from there, one evening at a time.
    if (playedToday || !at.isAfter(now)) at = at.add(const Duration(days: 1));
    at = outOfQuietHours(at);
    await _plugin.zonedSchedule(
      id: _dailyId,
      title: 'Daily challenge',
      body: "Today's run is ready. 25 eggs are waiting.",
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'daily',
    );
  }

  Future<void> _scheduleAway() async {
    final now = DateTime.now();
    var at = DateTime(now.year, now.month, now.day, awayHour)
        .add(const Duration(days: awayDays));
    at = outOfQuietHours(at);
    await _plugin.zonedSchedule(
      id: _awayId,
      title: 'EggQuest',
      body: 'It has been a few days. The daily challenge is waiting for you.',
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'daily',
    );
  }

  /// A run was finished. This is what keeps the come-back nudge honest, and it
  /// is also what lets the explanation sheet appear at a natural moment.
  Future<void> markPlayed() async {
    if (!supported) return;
    playedSince = true;
    await _write();
  }

  Future<void> markAsked() async {
    if (!supported) return;
    asked = true;
    await _write();
  }

  Future<void> setDaily(bool on) async {
    dailyOn = on;
    await _write();
  }

  Future<void> setAway(bool on) async {
    awayOn = on;
    await _write();
  }

  Future<void> setTime(int h, int m) async {
    hour = h.clamp(quietTo, quietFrom - 1);
    minute = m.clamp(0, 59);
    await _write();
  }

  /// The sheet is allowed to appear once, and only after a run.
  bool get shouldAsk => supported && !asked && playedSince;
}
