import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// Each tab's own colour pair and icon. The backdrop glow, the header badge
/// and the selected nav bubble all take it, so every section has a mood.
@immutable
class TabAccent {
  const TabAccent(this.label, this.a, this.b, this.icon, this.iconOff);

  final String label;
  final Color a;
  final Color b;
  final IconData icon;
  final IconData iconOff;

  LinearGradient get gradient =>
      LinearGradient(colors: [a, b], begin: Alignment.topLeft, end: Alignment.bottomRight);
}

const tabAccents = [
  TabAccent(
    'Home',
    Color(0xFF4F3BEA),
    Color(0xFF9B4DF0),
    Icons.space_dashboard_rounded,
    Icons.space_dashboard_outlined,
  ),
  TabAccent(
    'Activity',
    Color(0xFFF0545E),
    Color(0xFFFF9A44),
    Icons.receipt_long_rounded,
    Icons.receipt_long_outlined,
  ),
  TabAccent(
    'Wealth',
    Color(0xFF0FA37A),
    Color(0xFF14B8D4),
    Icons.insights_rounded,
    Icons.trending_up_rounded,
  ),
  TabAccent(
    'Split',
    Color(0xFF2F7BEF),
    Color(0xFF22C3D6),
    Icons.call_split_rounded,
    Icons.call_split_rounded,
  ),
  TabAccent(
    'Loans',
    Color(0xFFF08A12),
    Color(0xFFE5484D),
    Icons.request_quote_rounded,
    Icons.request_quote_outlined,
  ),
  TabAccent(
    'Vault',
    Color(0xFF7A3FF0),
    Color(0xFFD445C8),
    Icons.shield_rounded,
    Icons.shield_outlined,
  ),
];

/// Top of every tab: gradient badge, an eyebrow line, a bold title and a
/// subtitle, with round glass action buttons on the right.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.accent,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.leading,
    this.actions = const [],
  });

  final TabAccent accent;
  final String title;
  final String? eyebrow;
  final String? subtitle;

  /// Replaces the gradient icon badge (Home shows the logo).
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        children: [
          leading ?? HeaderBadge(accent: accent),
          Gaps.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (eyebrow != null)
                  Text(
                    eyebrow!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall?.copyWith(
                      color: dark ? Color.lerp(accent.a, Colors.white, 0.45) : accent.a,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) => LinearGradient(
                    colors: [
                      Theme.of(context).colorScheme.onSurface,
                      Color.lerp(
                        Theme.of(context).colorScheme.onSurface,
                        accent.a,
                        dark ? 0.35 : 0.55,
                      )!,
                    ],
                  ).createShader(r),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      height: 1.15,
                    ),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(color: c.muted),
                  ),
              ],
            ),
          ),
          for (final (i, a) in actions.indexed) ...[if (i > 0) Gaps.w8, a],
        ],
      ),
    );
  }
}

/// Rounded-square gradient tile with the tab icon and a soft glow.
class HeaderBadge extends StatelessWidget {
  const HeaderBadge({super.key, required this.accent, this.size = 46});

  final TabAccent accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: accent.gradient,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: accent.a.withValues(alpha: 0.38),
            blurRadius: size * 0.36,
            offset: Offset(0, size * 0.14),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Glossy highlight on the top-left.
          Positioned(
            left: -size * 0.25,
            top: -size * 0.35,
            child: Container(
              width: size * 0.9,
              height: size * 0.8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
          ),
          Center(
            child: Icon(accent.icon, color: Colors.white, size: size * 0.5),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _glassDecoration(BuildContext context, {double radius = 16}) {
  final cs = Theme.of(context).colorScheme;
  final c = HisabColors.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: cs.surfaceContainerLow.withValues(alpha: dark ? 0.7 : 0.78),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: c.border.withValues(alpha: dark ? 0.9 : 0.7)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.25 : 0.05),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

/// Round glass icon button for headers.
class HeaderAction extends StatelessWidget {
  const HeaderAction({super.key, required this.icon, required this.onPressed, this.tooltip});

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = DecoratedBox(
      decoration: _glassDecoration(context, radius: 15),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 22, color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

/// Gradient pill with an icon and a label, for the main header action.
class HeaderPill extends StatelessWidget {
  const HeaderPill({
    super.key,
    required this.accent,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final TabAccent accent;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: accent.gradient,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: accent.a.withValues(alpha: 0.32),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 16, 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: Colors.white),
                Gaps.w4,
                Text(
                  label,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A glass container sized to its child, for small controls in headers
/// (e.g. the month switcher).
class GlassPill extends StatelessWidget {
  const GlassPill({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      DecoratedBox(decoration: _glassDecoration(context, radius: 15), child: child);
}

/// Floating, rounded navigation bar. The selected tab becomes a glowing
/// gradient bubble in that tab's own colours.
class FloatingNav extends StatelessWidget {
  const FloatingNav({super.key, required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final t = Theme.of(context).textTheme;
    final accent = tabAccents[index];
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          height: 70,
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow.withValues(alpha: dark ? 0.9 : 0.94),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: c.border.withValues(alpha: dark ? 1 : 0.8)),
            boxShadow: [
              BoxShadow(
                color: accent.a.withValues(alpha: dark ? 0.28 : 0.18),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              for (final (i, a) in tabAccents.indexed)
                Expanded(
                  child: _NavItem(
                    accent: a,
                    selected: i == index,
                    muted: c.muted,
                    labelStyle: t.labelSmall,
                    onTap: () {
                      if (i != index) HapticFeedback.selectionClick();
                      onSelect(i);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.accent,
    required this.selected,
    required this.muted,
    required this.labelStyle,
    required this.onTap,
  });

  final TabAccent accent;
  final bool selected;
  final Color muted;
  final TextStyle? labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = selected
        ? (dark ? Color.lerp(accent.a, Colors.white, 0.4)! : accent.a)
        : muted;
    return Semantics(
      selected: selected,
      button: true,
      label: accent.label,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              width: selected ? 48 : 40,
              height: selected ? 34 : 30,
              decoration: BoxDecoration(
                gradient: selected
                    ? accent.gradient
                    : LinearGradient(
                        colors: [accent.a.withValues(alpha: 0), accent.b.withValues(alpha: 0)],
                      ),
                borderRadius: BorderRadius.circular(13),
                boxShadow: [
                  BoxShadow(
                    color: accent.a.withValues(alpha: selected ? 0.45 : 0),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(
                selected ? accent.icon : accent.iconOff,
                size: selected ? 21 : 22,
                color: selected ? Colors.white : muted,
              ),
            ),
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: (labelStyle ?? const TextStyle()).copyWith(
                  color: labelColor,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
                child: Text(
                  accent.label,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
