import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio.dart';
import '../notifications.dart';
import '../save_game.dart';

/// The one place reminders are explained and switched on.
///
/// It opens by itself once, the first time he comes back to home after a run,
/// so the ask lands after he has played rather than on a cold start. It is also
/// the settings page behind Profile > Notifications, so the switches and the
/// time are the same either way.
/// Set the moment the sheet is on its way up, so three rebuilds in a row
/// cannot stack three sheets on top of each other.
bool _asking = false;

Future<void> askReminders(BuildContext context, AppState state) async {
  if (_asking) return;
  if (!context.mounted) return;
  if (!Notify.instance.shouldAsk) return;
  // Only over home: never over the map or a run.
  final route = ModalRoute.of(context);
  if (route != null && !route.isCurrent) return;
  _asking = true;
  try {
    await Notify.instance.markAsked();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RemindersSheet(state: state, asking: true),
    );
  } finally {
    _asking = false;
  }
}

/// The same sheet, opened from the profile shelf. No asking, just the settings.
Future<void> showReminderSettings(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RemindersSheet(state: state, asking: false),
  );
}

class RemindersSheet extends StatefulWidget {
  const RemindersSheet({super.key, required this.state, required this.asking});

  final AppState state;
  final bool asking;

  @override
  State<RemindersSheet> createState() => _RemindersSheetState();
}

class _RemindersSheetState extends State<RemindersSheet> {
  late bool _daily = Notify.instance.dailyOn;
  late bool _away = Notify.instance.awayOn;
  bool _blocked = false;
  bool _busy = false;

  bool get _playedToday =>
      widget.state.save.lastDaily == SaveGame.todayKey();

  @override
  void initState() {
    super.initState();
    _checkBlocked();
  }

  Future<void> _checkBlocked() async {
    final on = await Notify.instance.permissionGranted();
    if (!mounted) return;
    setState(() {
      _blocked = !on && Notify.instance.dailyOn;
    });
    // Already allowed: make what is pending match the switches in front of him.
    if (on && (_daily || _away)) await _apply();
  }

  Future<void> _apply() async {
    await Notify.instance.refresh(playedToday: _playedToday);
  }

  /// Switching a reminder on has to end in one of three places: the system
  /// prompt, a granted permission, or a refusal we can explain. In every one
  /// of them the game keeps working.
  Future<void> _turnOn() async {
    if (_busy) return;
    setState(() => _busy = true);
    final granted = await Notify.instance.requestPermission();
    if (!mounted) return;
    if (!granted) {
      await Notify.instance.setDaily(false);
      await Notify.instance.setAway(false);
      if (!mounted) return;
      setState(() {
        _daily = false;
        _away = false;
        _blocked = true;
        _busy = false;
      });
      return;
    }
    await Notify.instance.setDaily(_daily);
    await Notify.instance.setAway(_away);
    await _apply();
    if (!mounted) return;
    setState(() {
      _blocked = false;
      _busy = false;
    });
  }

  Future<void> _toggleDaily(bool on) async {
    Sfx.instance.playCycle('click');
    setState(() => _daily = on);
    await Notify.instance.setDaily(on);
    if (on) {
      await _turnOn();
    } else {
      await _apply();
    }
  }

  Future<void> _toggleAway(bool on) async {
    Sfx.instance.playCycle('click');
    setState(() => _away = on);
    await Notify.instance.setAway(on);
    if (on) {
      await _turnOn();
    } else {
      await _apply();
    }
  }

  Future<void> _pickTime() async {
    Sfx.instance.playCycle('click');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: Notify.instance.hour, minute: Notify.instance.minute),
      helpText: 'Remind me at',
      builder: (ctx, child) {
        final media = MediaQuery.of(ctx);
        return MediaQuery(
          data: media.copyWith(alwaysUse24HourFormat: false),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;
    // Quiet hours are not a suggestion: the picker lands him back inside them.
    if (picked.hour < Notify.quietTo || picked.hour >= Notify.quietFrom) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Reminders stay between ${Notify.formatTime(Notify.quietTo, 0)} and '
            '${Notify.formatTime(Notify.quietFrom, 0)}. Pick a time in there and nothing '
            'wakes you at night.',
          ),
        ),
      );
      return;
    }
    await Notify.instance.setTime(picked.hour, picked.minute);
    await _apply();
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final on = _daily || _away;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FBFF),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 18 + MediaQuery.of(context).viewPadding.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.notifications_active_rounded,
                      size: 21, color: Color(0xFF0369A1)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.asking ? 'Want a nudge?' : 'Reminders',
                    style: const TextStyle(
                      fontFamily: 'Fredoka',
                      fontSize: 22,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'A reminder at 8:00 PM when the daily challenge is ready, and one if you '
              'have not played for a few days. Nothing between 10 PM and 8 AM, and you '
              'can change the time or turn them off whenever you like.',
              style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.5),
            ),
            const SizedBox(height: 14),
            _SwitchRow(
              icon: Icons.calendar_month_rounded,
              title: 'Daily challenge',
              subtitle: 'Every evening at ${Notify.instance.timeLabel}',
              value: _daily,
              onChanged: _busy ? null : _toggleDaily,
              trailing: _daily
                  ? GestureDetector(
                      onTap: _busy ? null : _pickTime,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          Notify.instance.timeLabel,
                          style: const TextStyle(
                            fontFamily: 'Fredoka',
                            fontSize: 13,
                            color: Color(0xFF0369A1),
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            _SwitchRow(
              icon: Icons.replay_rounded,
              title: 'Come back',
              subtitle: 'If you have not played for ${Notify.awayDays} days',
              value: _away,
              onChanged: _busy ? null : _toggleAway,
            ),
            if (_blocked) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Android is blocking EggQuest notifications, so nothing can be sent '
                      'until they are allowed in the phone settings.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF9A3412), height: 1.45),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        Sfx.instance.playCycle('click');
                        Notify.instance.openSystemSettings();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEA580C),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Text(
                          'Open phone settings',
                          style: TextStyle(
                            fontFamily: 'Fredoka',
                            fontSize: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: _busy
                    ? null
                    : () async {
                        Sfx.instance.playCycle('click');
                        if (!on || !await Notify.instance.permissionGranted()) {
                          await _turnOn();
                        } else {
                          await _apply();
                        }
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0EA5E9),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0EA5E9).withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      _busy
                          ? 'One moment…'
                          : (on ? 'Done' : 'Turn on reminders'),
                      style: const TextStyle(
                        fontFamily: 'Fredoka',
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF0369A1)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 15,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[trailing!, const SizedBox(width: 6)],
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF0EA5E9),
          ),
        ],
      ),
    );
  }
}
