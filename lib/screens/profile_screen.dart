import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../audio.dart';
import '../brand.dart';
import '../cloud.dart';
import '../save_game.dart';
import '../notifications.dart';
import '../widgets/reminders_sheet.dart';

/// The profile shelf: the small, quiet door at the bottom of home. Two pages
/// behind it for now - who made the game, and what it does with your data.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// The account area is one sheet: signed out it is the way in, signed in it
  /// is the account itself - the name, the photo, and the way out of it.
  Future<void> _openAccountSheet() async {
    Sfx.instance.playCycle('click');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Cloud.instance.signedIn
          ? _AccountSheet(save: widget.state.save, onChanged: widget.state.refresh, onDeleted: _afterDelete)
          : _SignInSheet(save: widget.state.save, onSynced: widget.state.refresh),
    );
    if (mounted) setState(() {});
  }

  void _afterDelete() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Account deleted. Your progress stays on this device.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = Cloud.instance.signedIn;
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5EC8F8), Color(0xFF38BDF8), kSkyBottom, Color(0xFF0369A1)],
            stops: [0, 0.3, 0.66, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        Sfx.instance.playCycle('click');
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Profile',
                              style: TextStyle(fontFamily: 'Fredoka', fontSize: 24, color: Colors.white)),
                          Text(
                            'The game, the studio, the small print',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 26),
                  children: [
                    _AccountCard(
                      signedIn: signedIn,
                      name: widget.state.save.name,
                      email: Cloud.instance.email,
                      photo: widget.state.save.photo,
                      onTap: _openAccountSheet,
                    ),
                    const SizedBox(height: 12),
                    if (Notify.instance.supported)
                      _Tile(
                        icon: Icons.notifications_active_rounded,
                        title: 'Notifications',
                        subtitle: Notify.instance.dailyOn
                            ? 'Daily reminder at ${Notify.instance.timeLabel}'
                            : 'Off. Tap to set a reminder',
                        onTap: () async {
                          Sfx.instance.playCycle('click');
                          await showReminderSettings(context, widget.state);
                          if (mounted) setState(() {});
                        },
                      ),
                    if (Notify.instance.supported) const SizedBox(height: 12),
                    _Tile(
                      icon: Icons.info_rounded,
                      title: 'About',
                      subtitle: 'Who makes EggQuest',
                      onTap: () {
                        Sfx.instance.playCycle('click');
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen()));
                      },
                    ),
                    const SizedBox(height: 12),
                    _Tile(
                      icon: Icons.shield_outlined,
                      title: 'Privacy Agreement',
                      subtitle: 'What is saved, and where it stays',
                      onTap: () {
                        Sfx.instance.playCycle('click');
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyScreen()));
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The account row at the top of the profile shelf. Guest is the default and
/// stays a complete way to play; the row opens the account area, which is the
/// only place an account is made, changed or deleted.
class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.signedIn,
    required this.name,
    required this.email,
    required this.photo,
    required this.onTap,
  });

  final bool signedIn;
  final String name;
  final String email;
  final String? photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Row(
        children: [
          _PhotoCircle(bytes: decodePhoto(photo), size: 40, signedIn: signedIn),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(signedIn ? name : 'Playing as a guest',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'Fredoka', fontSize: 16, color: Color(0xFF0F172A))),
                const SizedBox(height: 2),
                Text(
                  signedIn ? email : 'Progress stays on this device',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: signedIn ? const Color(0xFFF1F5F9) : const Color(0xFF0EA5E9),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                signedIn ? 'Account' : 'Sign in',
                style: TextStyle(
                  fontFamily: 'Fredoka',
                  fontSize: 13,
                  color: signedIn ? const Color(0xFF475569) : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A photo kept in the save as base64, or null when there is none or it no
/// longer decodes.
Uint8List? decodePhoto(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    return base64Decode(raw);
  } catch (_) {
    return null;
  }
}

/// The round picture in the account row and the account sheet: the player's
/// photo when they have set one, and a plain head shape when they have not.
class _PhotoCircle extends StatelessWidget {
  const _PhotoCircle({required this.bytes, required this.size, required this.signedIn, this.editable = false});

  final Uint8List? bytes;
  final double size;
  final bool signedIn;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final photo = bytes;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        shape: BoxShape.circle,
        border: editable ? Border.all(color: const Color(0xFF0EA5E9), width: 2) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: photo == null
          ? Icon(signedIn ? Icons.person_rounded : Icons.person_outline_rounded,
              size: size * 0.55, color: const Color(0xFF0369A1))
          : Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true),
    );
  }
}

/// The account itself, once there is one: the name he picked, the photo, and
/// under them the way out - sign out, and delete the account.
class _AccountSheet extends StatefulWidget {
  const _AccountSheet({required this.save, required this.onChanged, required this.onDeleted});

  final SaveGame save;
  final VoidCallback onChanged;
  final VoidCallback onDeleted;

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.save.name);
  Timer? _debounce;
  Uint8List? _photo;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _photo = decodePhoto(widget.save.photo);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    super.dispose();
  }

  /// The name is saved as he types, a beat after he stops: no save button to
  /// forget to press.
  void _nameChanged(String value) {
    final clean = value.trim();
    _debounce?.cancel();
    if (clean.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 700), () async {
      widget.save.name = clean;
      await widget.save.save();
      widget.onChanged();
    });
  }

  Future<void> _pickPhoto() async {
    Sfx.instance.playCycle('click');
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 320,
        maxHeight: 320,
        imageQuality: 82,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 260 * 1024) {
        if (mounted) setState(() => _error = 'That picture is too big. Try a smaller one.');
        return;
      }
      widget.save.photo = base64Encode(bytes);
      await widget.save.save();
      widget.onChanged();
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open your pictures. Try again.');
    }
  }

  Future<void> _signOut() async {
    Sfx.instance.playCycle('click');
    _debounce?.cancel();
    final clean = _name.text.trim();
    if (clean.isNotEmpty && clean != widget.save.name) {
      widget.save.name = clean;
      await widget.save.save();
    }
    try {
      await Cloud.instance.signOut();
    } catch (_) {
      // Already gone, or offline. Either way the device keeps its save.
    }
    widget.onChanged();
    if (mounted) Navigator.of(context).pop();
  }

  /// Deleting the account is a two-step thing on purpose: it is the one button
  /// here that cannot be undone, and the dialog says exactly what goes and what
  /// stays before anything happens.
  Future<void> _delete() async {
    Sfx.instance.playCycle('click');
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Delete your account?',
          style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, color: Color(0xFF0F172A)),
        ),
        content: const Text(
          'This deletes your EggQuest account: the email address and the save stored with it. '
          'The save on this phone stays, and you keep playing as a guest with the same progress. '
          'It cannot be undone.',
          style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep my account'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete account',
              style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (sure != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Cloud.instance.deleteAccount();
      widget.onChanged();
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onDeleted();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not delete the account. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Your account',
                      style: TextStyle(fontFamily: 'Fredoka', fontSize: 21, color: Color(0xFF0F172A))),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              Cloud.instance.email,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                GestureDetector(
                  onTap: _busy ? null : _pickPhoto,
                  child: Stack(
                    children: [
                      _PhotoCircle(bytes: _photo, size: 68, signedIn: true, editable: true),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5E9),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.photo_camera_rounded, size: 12, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _Field(
                    controller: _name,
                    hint: 'Your name',
                    icon: Icons.badge_outlined,
                    onChanged: _nameChanged,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Your name and picture show on this account. The game stays the same either way.',
              style: TextStyle(fontSize: 11.5, height: 1.4, color: Color(0xFF94A3B8)),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(fontSize: 12, height: 1.4, color: Color(0xFFDC2626))),
            ],
            const SizedBox(height: 16),
            GestureDetector(
              onTap: _busy ? null : _signOut,
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text('Sign out',
                    style: TextStyle(fontFamily: 'Fredoka', fontSize: 16, color: Color(0xFF475569))),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _busy ? null : _delete,
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFCA5A5), width: 1.5),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, valueColor: AlwaysStoppedAnimation(Color(0xFFDC2626))),
                      )
                    : const Text('Delete account',
                        style: TextStyle(
                            fontFamily: 'Fredoka', fontSize: 16, color: Color(0xFFDC2626))),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Deleting removes the account and the save stored with it. The progress on this device stays.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, height: 1.35, color: Color(0xFF94A3B8)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Email and password only. On success the cloud row wins when the account
/// already has one; otherwise the save on this device is pushed up.
class _SignInSheet extends StatefulWidget {
  const _SignInSheet({required this.save, required this.onSynced});

  final SaveGame save;
  final VoidCallback onSynced;

  @override
  State<_SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends State<_SignInSheet> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _create = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final mail = _email.text.trim();
    final password = _password.text;
    if (!mail.contains('@') || mail.length < 5) {
      setState(() => _error = 'Enter your email address.');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Passwords are at least 6 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    if (!await Cloud.ensureReady()) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'No connection yet. Check your internet and try again.';
      });
      return;
    }
    try {
      if (_create) {
        final needsConfirm = await Cloud.instance.signUp(mail, password);
        if (needsConfirm) {
          if (!mounted) return;
          setState(() {
            _busy = false;
            _create = false;
            _notice = 'Check your inbox to confirm the address, then sign in.';
          });
          return;
        }
      } else {
        await Cloud.instance.signIn(mail, password);
      }
      final cloud = await Cloud.instance.pull();
      if (cloud != null) {
        await widget.save.adopt(cloud);
      } else {
        await widget.save.save();
      }
      widget.onSynced();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _message(e);
      });
    }
  }

  String _message(Object e) {
    if (e is CloudOffline) {
      return 'No connection yet. Check your internet and try again.';
    }
    if (e is AuthException) {
      final code = (e.code ?? '').toLowerCase();
      final msg = e.message.toLowerCase();
      if (code == 'invalid_credentials' || msg.contains('invalid login credentials')) {
        return 'That email and password do not match an account.';
      }
      if (code == 'user_already_exists' || msg.contains('already registered')) {
        return 'That email already has an account. Sign in instead.';
      }
      if (code == 'email_not_confirmed' || msg.contains('not confirmed')) {
        return 'Confirm the address from the email we sent, then sign in.';
      }
      if (code == 'over_email_send_rate_limit' || code == 'over_request_rate_limit' || msg.contains('rate limit')) {
        return 'Too many tries. Wait a minute, then try again.';
      }
      if (code == 'weak_password' || msg.contains('password')) {
        return 'That password is not accepted. Use at least 6 characters.';
      }
      if (code == 'email_address_invalid' || msg.contains('email')) {
        return 'That email address is not accepted.';
      }
      if (code == 'signup_disabled' || msg.contains('signups not allowed')) {
        return 'New accounts are closed right now.';
      }
      // Anything the server actually said beats a guess about the network.
      return e.message.isEmpty ? 'The server refused that. Try again.' : e.message;
    }
    final text = e.toString();
    if (text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('Failed host lookup') ||
        text.contains('XMLHttpRequest error') ||
        text.contains('TimeoutException') ||
        text.contains('Connection refused')) {
      return 'No connection to the server. Check your internet and try again.';
    }
    return 'Could not reach the server. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_create ? 'Create your account' : 'Sign in',
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 21, color: Color(0xFF0F172A))),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Keep your birds, stars and best runs on every device. Guest play keeps working either way.',
              style: TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            _Field(
              controller: _email,
              hint: 'Email',
              icon: Icons.alternate_email_rounded,
              keyboard: TextInputType.emailAddress,
            ),
            const SizedBox(height: 10),
            _Field(
              controller: _password,
              hint: 'Password',
              icon: Icons.lock_outline_rounded,
              obscure: true,
            ),
            if (_notice != null) ...[
              const SizedBox(height: 12),
              Text(_notice!, style: const TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF0284C7))),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(fontSize: 12, height: 1.4, color: Color(0xFFDC2626))),
            ],
            const SizedBox(height: 16),
            GestureDetector(
              onTap: _submit,
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF0EA5E9),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: const Color(0xFF0EA5E9).withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.4, valueColor: AlwaysStoppedAnimation(Colors.white)),
                      )
                    : Text(_create ? 'Create account' : 'Sign in',
                        style: const TextStyle(fontFamily: 'Fredoka', fontSize: 17, color: Colors.white)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _create = !_create;
                        _error = null;
                        _notice = null;
                      }),
              child: Text(
                _create ? 'I already have an account' : 'New here? Create an account',
                style: const TextStyle(fontFamily: 'Fredoka', fontSize: 13.5, color: Color(0xFF0369A1)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.icon,
    this.obscure = false,
    this.keyboard,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscure;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      onChanged: onChanged,
      autocorrect: false,
      enableSuggestions: false,
      style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF94A3B8)),
        prefixIcon: Icon(icon, size: 18, color: const Color(0xFF94A3B8)),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'About',
      children: [
        const Text(
          'EggQuest (EggFlap Level Journey) is made by LookersHub.',
          style: TextStyle(fontFamily: 'Fredoka', fontSize: 20, height: 1.3, color: Colors.white),
        ),
        const SizedBox(height: 14),
        const _Body(
          'A one-tap flying game with eight birds to collect, each with its own perk. '
          'Built with Flutter, so the same build plays in a browser and on Android.',
        ),
        const SizedBox(height: 18),
        _LinkRow(
          label: 'Portfolio',
          value: kPortfolioLabel,
          url: kPortfolioUrl,
        ),
        const SizedBox(height: 10),
        _LinkRow(
          label: 'LookersHub',
          value: kLookersHubSiteUrl.replaceFirst('https://', ''),
          url: kLookersHubSiteUrl,
        ),
        const SizedBox(height: 22),
        const _Body('Made by Abdelrahman Moataz.', alpha: 0.7),
      ],
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Page(
      title: 'Privacy Agreement',
      children: const [
        _Body(
          'EggQuest keeps your progress on this device. If you never sign in there is no '
          'account, and nothing about your play is uploaded anywhere.',
          alpha: 1,
        ),
        SizedBox(height: 16),
        _Heading('Playing as a guest'),
        _Body(
          'Guest play is the default and needs nothing from you. Your save is written to '
          'this browser\'s local storage, or to the app\'s own private storage on Android, '
          'and it stays there.',
        ),
        SizedBox(height: 16),
        _Heading('Playing with an account'),
        _Body(
          'Signing in from the Profile page is optional. With an account, your save is also '
          'stored under your email address in the game\'s database, so the same birds, stars '
          'and best runs follow you to another device or browser. Signing in loads the copy '
          'in your account; if the account has none yet, the save on this device becomes it. '
          'Signing out leaves the save on the device and stops any upload.',
        ),
        SizedBox(height: 16),
        _Heading('What the game saves'),
        _Body(
          'The level you have reached, the stars you have earned, your egg balance, '
          'which birds you own and which one you are flying, your best scores for the '
          'normal, endless and daily runs, and whether sound is on.',
        ),
        SizedBox(height: 16),
        _Heading('Where it is saved'),
        _Body(
          'On this device as described above. When you are signed in it is also sent over '
          'an encrypted connection to Supabase, the database service that hosts the game\'s '
          'account system, and stored there in a row only your account can read or change.',
        ),
        SizedBox(height: 16),
        _Heading('Your email and password'),
        _Body(
          'The address you sign up with is stored with the account so you can sign in again. '
          'The password is stored only as a hash by Supabase; the game never sees it and '
          'cannot read it back.',
        ),
        SizedBox(height: 16),
        _Heading('What leaves the device'),
        _Body(
          'As a guest, nothing. With an account, only the save described above and the email '
          'address you signed up with. There are no analytics, no ads and no tracking of any '
          'kind, signed in or not.',
        ),
        SizedBox(height: 16),
        _Heading('Deleting your progress'),
        _Body(
          'Clearing this site\'s data in your browser, or the app\'s storage on Android, erases '
          'the save on this device and it cannot be recovered. If you were signed in, the copy '
          'in your account stays, and signing in again brings it back. Deleting the account '
          'removes that copy as well.',
        ),
        SizedBox(height: 16),
        _Heading('Links out'),
        _Body(
          'The Portfolio and LookersHub links open in your browser. Those sites are '
          'governed by their own privacy terms, not this one.',
        ),
        SizedBox(height: 16),
        _Heading('Changes'),
        _Body(
          'If the game starts storing anything else, this page will say so before that happens.',
        ),
        SizedBox(height: 18),
        _Body('Last updated 8 December 2026.', alpha: 0.6),
      ],
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5EC8F8), Color(0xFF38BDF8), kSkyBottom, Color(0xFF0369A1)],
            stops: [0, 0.3, 0.66, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        Sfx.instance.playCycle('click');
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(title,
                          style: const TextStyle(fontFamily: 'Fredoka', fontSize: 24, color: Colors.white)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.text, {this.alpha = 0.88});

  final String text;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(fontSize: 13.5, height: 1.5, color: Colors.white.withValues(alpha: alpha)),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(fontFamily: 'Fredoka', fontSize: 15, color: Colors.white),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.value, required this.url});

  final String label;
  final String value;
  final String url;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Sfx.instance.playCycle('click');
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.8))),
                ],
              ),
            ),
            Icon(Icons.arrow_outward_rounded, color: Colors.white.withValues(alpha: 0.85), size: 18),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: const Color(0xFF0369A1)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 16, color: Color(0xFF0F172A))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
