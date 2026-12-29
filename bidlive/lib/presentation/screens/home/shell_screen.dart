import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';

class ShellScreen extends StatelessWidget {
  final Widget child;
  const ShellScreen({super.key, required this.child});

  static const _items = [
    (
      path: '/',
      label: 'Home',
      icon: Icons.home_outlined,
      active: Icons.home_rounded
    ),
    (
      path: '/my-bids',
      label: 'My Bids',
      icon: Icons.gavel_outlined,
      active: Icons.gavel_rounded
    ),
    (
      path: '/create-auction',
      label: 'Sell',
      icon: Icons.add_rounded,
      active: Icons.add_rounded
    ),
    (
      path: '/notifications',
      label: 'Alerts',
      icon: Icons.notifications_outlined,
      active: Icons.notifications_rounded
    ),
    (
      path: '/profile',
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      active: Icons.person_rounded
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final selected = _items.indexWhere((item) => item.path == path);
    final colors = context.palette;
    final dark = colors.brightness == Brightness.dark;
    final radius = BorderRadius.circular(40);
    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Align(
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 548),
            height: 70,
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? .36 : .14),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                    spreadRadius: -4),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.surfaceContainerLow.withValues(alpha: .9),
                        colors.surfaceContainerLow.withValues(alpha: .74),
                        colors.surfaceContainer.withValues(alpha: .88),
                      ],
                    ),
                    border:
                        Border.all(color: dark ? Colors.white24 : Colors.white),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Stack(fit: StackFit.expand, children: [
                        _LiquidHighlight(index: selected, count: _items.length),
                        Row(children: [
                          for (final (i, item) in _items.indexed)
                            Expanded(
                                child: i == 2
                                    ? Center(
                                        child: _SellButton(
                                            onTap: () =>
                                                context.push(item.path)))
                                    : _TabButton(
                                        label: item.label,
                                        icon: selected == i
                                            ? item.active
                                            : item.icon,
                                        selected: selected == i,
                                        onTap: () => context.go(item.path),
                                      )),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The leading edge moves first, then the trailing edge catches up.
// Coordinates are in tab widths so resizing never shifts the selected tab.
class _LiquidTween extends Tween<Rect> {
  _LiquidTween(int index)
      : super(end: Rect.fromLTWH(index.toDouble(), 0, 1, 1));

  @override
  Rect lerp(double t) {
    final a = begin!;
    final b = end!;
    final forward = b.center.dx > a.center.dx;
    final lead = Curves.easeOutCubic.transform(t);
    final tail = Curves.easeInOutCubic.transform(t);
    return Rect.fromLTRB(lerpDouble(a.left, b.left, forward ? tail : lead)!, 0,
        lerpDouble(a.right, b.right, forward ? lead : tail)!, 1);
  }
}

class _LiquidHighlight extends StatelessWidget {
  final int index;
  final int count;
  const _LiquidHighlight({required this.index, required this.count});

  @override
  Widget build(BuildContext context) {
    final primary = context.palette.primary;
    return LayoutBuilder(builder: (context, constraints) {
      final unit = constraints.maxWidth / count;
      return TweenAnimationBuilder<Rect>(
        tween: _LiquidTween(index),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 390),
        builder: (context, rect, child) => Stack(children: [
          PositionedDirectional(
              start: rect.left * unit,
              width: rect.width * unit,
              top: 0,
              bottom: 0,
              child: child!),
        ]),
        child: DecoratedBox(
            decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primary.withValues(alpha: .19),
                primary.withValues(alpha: .08)
              ]),
          border: Border.all(color: primary.withValues(alpha: .22)),
        )),
      );
    });
  }
}

class _TabButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TabButton(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? context.palette.primary : context.palette.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: SizedBox.expand(
            child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 2),
            Flexible(
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        maxLines: 1,
                        style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)))),
          ],
        )),
      ),
    );
  }
}

class _SellButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SellButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffa563f4), AppTheme.brand, Color(0xff6020b4)]),
        border: Border.all(color: Colors.white38),
        boxShadow: [
          BoxShadow(
              color: AppTheme.brand.withValues(alpha: .38),
              blurRadius: 14,
              offset: const Offset(0, 4))
        ],
      ),
      child: IconButton(
        tooltip: 'Sell an item',
        onPressed: onTap,
        style: IconButton.styleFrom(minimumSize: const Size.square(48)),
        icon: const Icon(Icons.add_rounded, color: Colors.white, size: 27),
      ),
    );
  }
}
