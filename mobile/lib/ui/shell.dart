import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/aurora.dart';
import 'activity/activity_screen.dart';
import 'chrome.dart';
import 'entry/quick_add.dart';
import 'home/home_screen.dart';
import 'loans/loans_screen.dart';
import 'split/split_screen.dart';
import 'vault/vault_screen.dart';
import 'wealth/wealth_screen.dart';

final tabProvider = NotifierProvider<TabIndex, int>(TabIndex.new);

class TabIndex extends Notifier<int> {
  @override
  int build() => 0;

  void go(int index) => state = index;
}

/// Six sections in a swipeable [PageView], kept alive so switching never
/// loses scroll position, typed text or an unlocked Vault. Adding and editing
/// always happen on their own screens, so a swipe can't interrupt a save.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _pages = [
    HomeScreen(),
    ActivityScreen(),
    WealthScreen(),
    SplitScreen(),
    LoansScreen(),
    VaultScreen(),
  ];

  final _controller = PageController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _show(int index) {
    if (!_controller.hasClients) return;
    final current = _controller.page?.round() ?? index;
    if (current == index) return;
    // Next door: slide. Further: jump, so we don't flash through every tab.
    if ((current - index).abs() == 1) {
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _controller.jumpToPage(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(tabProvider);
    // Tabs can also be changed from inside a page (e.g. Home → Vault).
    ref.listen(tabProvider, (_, next) => _show(next));
    final scaffold = Scaffold(
      body: PageView(
        controller: _controller,
        onPageChanged: (i) {
          FocusManager.instance.primaryFocus?.unfocus();
          if (ref.read(tabProvider) != i) ref.read(tabProvider.notifier).go(i);
        },
        children: [for (final p in _pages) _KeepAlive(child: p)],
      ),
      floatingActionButton: index <= 1
          ? FloatingActionButton.extended(
              heroTag: 'add',
              backgroundColor: tabAccents[index].a,
              foregroundColor: Colors.white,
              onPressed: () => showQuickAdd(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add'),
            )
          : null,
      bottomNavigationBar: FloatingNav(index: index, onSelect: ref.read(tabProvider.notifier).go),
    );
    // The backdrop glow blends between tab colours as you swipe.
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final page = _controller.hasClients && _controller.position.hasContentDimensions
            ? (_controller.page ?? index.toDouble())
            : index.toDouble();
        final p = page.clamp(0, tabAccents.length - 1).toDouble();
        final lo = p.floor();
        final hi = p.ceil();
        final f = p - lo;
        return AuroraBackground(
          primary: Color.lerp(tabAccents[lo].a, tabAccents[hi].a, f),
          secondary: Color.lerp(tabAccents[lo].b, tabAccents[hi].b, f),
          child: child!,
        );
      },
      child: RepaintBoundary(child: scaffold),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
