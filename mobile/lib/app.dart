import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'data/providers.dart';
import 'data/reset.dart';
import 'data/seed.dart';
import 'ui/lock.dart';
import 'ui/logo.dart';
import 'ui/shell.dart';

/// Offline, single-user app: no login, no server. On start it loads your
/// seed data (first launch only), adds due SIPs and reads new bank SMS.
class HisabApp extends ConsumerStatefulWidget {
  const HisabApp({super.key});

  @override
  ConsumerState<HisabApp> createState() => _HisabAppState();
}

class _HisabAppState extends ConsumerState<HisabApp> with WidgetsBindingObserver {
  late final Future<void> _ready = _start();
  Timer? _autoRefresh;
  int? _autoMinutes;
  Timer? _debounce;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // A new SMS / notification while the app is open: update within seconds
    // (debounced, since several can arrive together).
    ref.read(smsChannelProvider).onQueued(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), () => unawaited(_refresh()));
    });
  }

  /// Re-checks every [minutes] while the app is open (0 = off).
  void _setAutoRefresh(int minutes) {
    _autoRefresh?.cancel();
    _autoRefresh = minutes <= 0
        ? null
        : Timer.periodic(Duration(minutes: minutes), (_) {
            if (_foreground) unawaited(_refresh());
          });
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _start() async {
    final ledger = ref.read(ledgerProvider);
    await seedIfFirstLaunch(ledger, ref.read(backupProvider));
    // One-time fresh start asked for on 10 Nov 2026: starting data again, SIPs
    // on the 2nd of each month (November already in the invested amounts).
    if (await ledger.pref('startOver.2026-11-10') == null) {
      if (await startOver(ledger, ref.read(backupProvider))) await ledger.setSipDayForAll(2);
      await ledger.setPref('startOver.2026-11-10', DateTime.now().toIso8601String());
    }
    await ref.read(ledgerProvider).categorizeAppSpends();
    await _refresh();
  }

  Future<void> _refresh() async {
    try {
      final ledger = ref.read(ledgerProvider);
      await ledger.runAutoSip();
      // Once: bring in the last 6 months of bank SMS as history, so Activity
      // and App Spends show past months (balances are not changed).
      if (await ledger.pref('backfill.180') == null &&
          await ref.read(smsChannelProvider).hasPermission()) {
        await ref.read(smsSyncProvider).importPast(180);
        await ledger.setPref('backfill.180', DateTime.now().toIso8601String());
      }
      // Once: re-read past SMS with the app engine to fill in missed apps.
      if (await ledger.pref('rescanApps.v1') == null &&
          await ref.read(smsChannelProvider).hasPermission()) {
        await ref.read(smsSyncProvider).rescanApps();
        await ledger.setPref('rescanApps.v1', DateTime.now().toIso8601String());
      }
      await ref.read(smsSyncProvider).run();
      await ledger.fileOldReviewsAsHistory();
    } on Object {
      // Best effort; Settings shows SMS status and has "Sync now".
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
    if (state == AppLifecycleState.paused) ref.read(lockControllerProvider.notifier).onBackground();
    if (state == AppLifecycleState.resumed) ref.read(lockControllerProvider.notifier).onResume();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = ref.watch(autoRefreshMinutesProvider);
    if (minutes != _autoMinutes) {
      _autoMinutes = minutes;
      _setAutoRefresh(minutes);
    }
    return MaterialApp(
      title: 'Hisab',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: FutureBuilder<void>(
        future: _ready,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const _Splash();
          return const LockGate(child: AppShell());
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: c.hero),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HisabLogo(size: 120, plain: true),
              Text(
                'hisab',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
