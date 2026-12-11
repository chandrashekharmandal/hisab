import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../data/providers.dart';
import 'logo.dart';

/// Fingerprint / face / screen-lock check, done entirely by the phone.
class Authenticator {
  Authenticator([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;
  DateTime? _lastOk;

  /// Why the last [authenticate] call failed, in plain words (null if it
  /// passed or you cancelled).
  String? lastError;

  Future<bool> get isAvailable async {
    try {
      return await _auth.isDeviceSupported();
    } on Object catch (e) {
      debugPrint('Hisab auth: isDeviceSupported failed: $e');
      return false;
    }
  }

  /// True when the user passed, or the phone has no screen lock at all.
  /// A success is remembered for [grace] so you aren't asked repeatedly.
  Future<bool> authenticate(String reason, {Duration grace = Duration.zero}) async {
    lastError = null;
    final last = _lastOk;
    if (grace > Duration.zero && last != null && DateTime.now().difference(last) < grace) {
      return true;
    }
    if (!await isAvailable) {
      // No PIN / pattern / fingerprint on this phone: nothing to check with.
      _lastOk = DateTime.now();
      return true;
    }
    try {
      final ok = await _auth.authenticate(localizedReason: reason);
      if (ok) _lastOk = DateTime.now();
      return ok;
    } on LocalAuthException catch (e) {
      debugPrint('Hisab auth: ${e.code} ${e.description}');
      switch (e.code) {
        case LocalAuthExceptionCode.noCredentialsSet:
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.noBiometricsEnrolled:
          _lastOk = DateTime.now();
          return true;
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
          return false;
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          lastError = 'Too many tries. Unlock the phone with your PIN, then try again.';
          return false;
        default:
          lastError = 'Couldn’t verify (${e.code.name}). Try again.';
          return false;
      }
    } on Object catch (e) {
      debugPrint('Hisab auth error: $e');
      lastError = 'Couldn’t start fingerprint check: $e';
      return false;
    }
  }
}

/// Runs [Authenticator.authenticate] and shows why it failed, if it did.
Future<bool> verifyUser(
  BuildContext context,
  WidgetRef ref,
  String reason, {
  Duration grace = const Duration(minutes: 2),
}) async {
  final auth = ref.read(authenticatorProvider);
  final ok = await auth.authenticate(reason, grace: grace);
  final err = auth.lastError;
  if (!ok && err != null && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(err)));
  }
  return ok;
}

final authenticatorProvider = Provider<Authenticator>((ref) => Authenticator());

/// `true` while the app is locked.
class LockController extends Notifier<bool> {
  DateTime? _backgroundAt;

  @override
  bool build() => false;

  Future<void> lockIfEnabled() async {
    final enabled = await ref.read(ledgerProvider).pref('appLock') != 'off';
    if (enabled && await ref.read(authenticatorProvider).isAvailable) state = true;
  }

  void onBackground() => _backgroundAt = DateTime.now();

  /// Re-locks after a minute in the background.
  void onResume() {
    final at = _backgroundAt;
    _backgroundAt = null;
    if (at != null && DateTime.now().difference(at) > const Duration(minutes: 1)) {
      unawaited(lockIfEnabled());
    }
  }

  Future<void> unlock() async {
    if (await ref.read(authenticatorProvider).authenticate('Unlock Hisab')) state = false;
  }
}

final lockControllerProvider = NotifierProvider<LockController, bool>(LockController.new);

class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> {
  @override
  void initState() {
    super.initState();
    unawaited(() async {
      final lock = ref.read(lockControllerProvider.notifier);
      await lock.lockIfEnabled();
      if (ref.read(lockControllerProvider)) await lock.unlock();
    }());
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(lockControllerProvider);
    return Stack(
      children: [
        widget.child,
        if (locked) const Positioned.fill(child: _LockScreen()),
      ],
    );
  }
}

class _LockScreen extends ConsumerWidget {
  const _LockScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = HisabColors.of(context);
    return Material(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: c.hero),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const HisabLogo(size: 96, plain: true),
                ),
                Gaps.h24,
                const Text(
                  'Hisab is locked',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                ),
                Gaps.h8,
                Text(
                  'Your balances and card details stay on this phone.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                ),
                const Spacer(flex: 3),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: c.heroStart,
                    ),
                    onPressed: () => ref.read(lockControllerProvider.notifier).unlock(),
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: const Text('Unlock'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
