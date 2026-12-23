import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/utils.dart';

/// One tab of the bottom bar.
typedef BottomItem = ({IconData icon, IconData activeIcon, String label, int badge});

/// A see-through bar in the header's colours, floating over the page. The
/// active tab's icon rises out of it in a round bubble that slides from tab to
/// tab. The page scrolls on behind (the shell uses `extendBody`), so lists add
/// the bottom padding to their own.
class AppBottomBar extends StatelessWidget {
  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;
  const AppBottomBar({super.key, required this.items, required this.index, required this.onTap});

  static const double _bar = 62, _bubble = 46, _rise = 10;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(4);
    final on = AppColors.store.onHeader;
    final alpha = context.isDark ? 0.66 : 0.62;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox(
          height: _bar + _rise,
          child: LayoutBuilder(
            builder: (context, box) {
              final slot = box.maxWidth / items.length;
              return TweenAnimationBuilder<double>(
                tween: Tween(end: index.toDouble()),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                builder: (context, at, _) => Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: _bar,
                      child: ClipRRect(
                        borderRadius: radius,
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Ink(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [for (final c in AppColors.headerGradient.colors) c.withValues(alpha: alpha)]),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < items.length; i++)
                                    Expanded(
                                      child: Semantics(
                                        button: true,
                                        selected: i == index,
                                        child: InkWell(
                                          onTap: () => onTap(i),
                                          child: _Tab(items[i], selected: i == index),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // slides to the active tab; taps go to the tab underneath
                    Positioned(
                      top: 0,
                      left: at * slot + (slot - _bubble) / 2,
                      width: _bubble,
                      height: _bubble,
                      child: GestureDetector(
                        onTap: () => onTap(index),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            // see-through like the bar; the shadow is light as it shows through
                            gradient: LinearGradient(colors: [for (final c in AppColors.headerGradient.colors) c.withValues(alpha: 0.7)]),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
                          child: Center(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                              child: _BadgedIcon(items[index], key: ValueKey(index), icon: items[index].activeIcon, size: 24, color: on),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// keeps white readable where the see-through bar is over a light page
const _shade = [Shadow(color: Color(0x59000000), blurRadius: 3)];

class _BadgedIcon extends StatelessWidget {
  final BottomItem item;
  final IconData icon;
  final double size;
  final Color color;
  final List<Shadow>? shadows;
  const _BadgedIcon(this.item, {super.key, required this.icon, required this.size, required this.color, this.shadows});

  @override
  Widget build(BuildContext context) => Badge(
        isLabelVisible: item.badge > 0,
        label: Text(item.badge > 99 ? '99+' : '${item.badge}'),
        backgroundColor: AppColors.accent,
        textColor: const Color(0xFF1F2937),
        child: Icon(icon, size: size, color: color, shadows: shadows),
      );
}

class _Tab extends StatelessWidget {
  final BottomItem item;
  final bool selected;
  const _Tab(this.item, {required this.selected});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.store.onHeader.withValues(alpha: selected ? 1 : 0.72);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // the active icon is up in the bubble
        SizedBox(
          height: 28,
          child: selected ? null : _BadgedIcon(item, icon: item.icon, size: 23, color: color, shadows: _shade),
        ),
        const SizedBox(height: 3),
        Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontSize: 11, color: color, fontWeight: selected ? FontWeight.w800 : FontWeight.w500, shadows: _shade),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
