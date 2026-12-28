import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'resident_theme.dart';

/// A single destination inside [PadaroFloatingNavBar].
@immutable
class PadaroNavDestination {
  const PadaroNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badgeCount;
}

/// Floating pill navigation bar with a grounded drop shadow, animated sliding
/// active indicator, and springy icon feedback.
class PadaroFloatingNavBar extends StatelessWidget {
  const PadaroFloatingNavBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.pillKey,
  });

  final List<PadaroNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Key? pillKey;

  static const double barHeight = 64;
  static const double bottomMargin = 10;

  /// Bottom padding for scrollables drawn behind this bar.
  ///
  /// Under `Scaffold(extendBody: true)`, the body's bottom inset already
  /// equals the full bar height (fade, pill, margin, and home indicator), so
  /// this adds breathing room so the last card clears the fade.
  static double scrollClearance(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + PadaroSpace.lg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final motionDuration = PadaroMotion.of(
      context,
      const Duration(milliseconds: 260),
    );
    final safeIndex = selectedIndex.clamp(0, destinations.length - 1);
    final effectiveBarHeight = math.max(
      barHeight,
      36.0 + MediaQuery.textScalerOf(context).scale(24.0) * 1.15,
    );

    final barFill = colors.surface;
    final barBorder = colors.outlineVariant.withValues(
      alpha: isDark ? 0.9 : 0.85,
    );
    final indicatorFill = isDark
        ? colors.primaryContainer
        : colors.primaryContainer.withValues(alpha: 0.9);
    final indicatorBorder = isDark
        ? colors.primary.withValues(alpha: 0.28)
        : colors.primary.withValues(alpha: 0.12);
    final activeForeground = isDark
        ? colors.onPrimaryContainer
        : colors.primary;
    final inactiveForeground = colors.onSurfaceVariant;
    final canvas = theme.scaffoldBackgroundColor;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: canvas,
        border: Border(
          top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.7)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            PadaroSpace.md,
            PadaroSpace.md,
            PadaroSpace.md,
            bottomMargin,
          ),
          child: DecoratedBox(
            key: pillKey,
            decoration: BoxDecoration(
              color: barFill,
              borderRadius: BorderRadius.circular(PadaroRadius.pill),
              border: Border.all(color: barBorder, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                  blurRadius: isDark ? 24 : 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(PadaroRadius.pill),
              child: SizedBox(
                height: effectiveBarHeight,
                child: Padding(
                  padding: const EdgeInsets.all(PadaroSpace.xs),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final count = destinations.length;
                      final slotWidth = constraints.maxWidth / count;
                      final indicatorLeft = slotWidth * safeIndex;

                      return Stack(
                        children: [
                          AnimatedPositioned(
                            duration: motionDuration,
                            curve: Curves.easeOutCubic,
                            left: indicatorLeft,
                            top: 0,
                            bottom: 0,
                            width: slotWidth,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: indicatorFill,
                                borderRadius: BorderRadius.circular(
                                  PadaroRadius.pill,
                                ),
                                border: Border.all(
                                  color: indicatorBorder,
                                  width: 1,
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              for (var i = 0; i < count; i++)
                                Expanded(
                                  child: _NavPillItem(
                                    destination: destinations[i],
                                    selected: i == safeIndex,
                                    activeColor: activeForeground,
                                    inactiveColor: inactiveForeground,
                                    badgeBackground: colors.tertiary,
                                    badgeForeground: colors.onTertiary,
                                    motionDuration: motionDuration,
                                    onTap: () {
                                      if (i != safeIndex) {
                                        HapticFeedback.selectionClick();
                                      }
                                      onDestinationSelected(i);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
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

class _NavPillItem extends StatelessWidget {
  const _NavPillItem({
    required this.destination,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.badgeBackground,
    required this.badgeForeground,
    required this.motionDuration,
    required this.onTap,
  });

  final PadaroNavDestination destination;
  final bool selected;
  final Color activeColor;
  final Color inactiveColor;
  final Color badgeBackground;
  final Color badgeForeground;
  final Duration motionDuration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : inactiveColor;
    final iconWidget = Icon(
      selected ? destination.selectedIcon : destination.icon,
      key: ValueKey(selected),
      size: 21,
      color: color,
    );

    final badgedIcon = destination.badgeCount > 0
        ? Badge.count(
            count: destination.badgeCount,
            backgroundColor: badgeBackground,
            textColor: badgeForeground,
            alignment: AlignmentDirectional.topEnd,
            offset: const Offset(10, -6),
            child: iconWidget,
          )
        : iconWidget;

    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: destination.badgeCount > 0
          ? '${destination.label}, ${destination.badgeCount} unread'
          : destination.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(PadaroRadius.pill),
          splashColor: activeColor.withValues(alpha: 0.12),
          focusColor: activeColor.withValues(alpha: 0.18),
          highlightColor: Colors.transparent,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.08 : 1.0,
                    duration: motionDuration,
                    curve: Curves.easeOutBack,
                    child: badgedIcon,
                  ),
                  const SizedBox(height: 2),
                  AnimatedDefaultTextStyle(
                    duration: motionDuration,
                    curve: Curves.easeOutCubic,
                    style:
                        (Theme.of(context).textTheme.labelSmall ??
                                const TextStyle())
                            .copyWith(
                              color: color,
                              fontSize: 12,
                              height: 1.15,
                              letterSpacing: -0.15,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                    child: Text(
                      destination.label,
                      maxLines: 2,
                      softWrap: true,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Preserves offscreen tab state like [IndexedStack] while smoothly fading
/// and gently lifting the newly active tab into view.
///
/// By default, unvisited tabs are mounted lazily on first visit (and via
/// [PadaroAnimatedTabStack.builder], not even constructed until visited).
class PadaroAnimatedTabStack extends StatefulWidget {
  const PadaroAnimatedTabStack({
    super.key,
    required this.index,
    required List<Widget> this.children,
    this.lazy = true,
    this.eagerIndices = const {},
  }) : itemCount = null,
       itemBuilder = null;

  const PadaroAnimatedTabStack.builder({
    super.key,
    required this.index,
    required int this.itemCount,
    required IndexedWidgetBuilder this.itemBuilder,
    this.eagerIndices = const {},
  }) : children = null,
       lazy = true;

  final int index;
  final List<Widget>? children;
  final int? itemCount;
  final IndexedWidgetBuilder? itemBuilder;
  final bool lazy;
  final Set<int> eagerIndices;

  @override
  State<PadaroAnimatedTabStack> createState() => _PadaroAnimatedTabStackState();
}

class _PadaroAnimatedTabStackState extends State<PadaroAnimatedTabStack> {
  final Set<int> _mountedIndices = <int>{};
  int? _freshlyMountedIndex;

  int get _count => widget.itemCount ?? widget.children!.length;

  void _syncMountedIndices({required bool animateIfNew}) {
    final count = _count;
    _mountedIndices.removeWhere((i) => i < 0 || i >= count);
    if (!widget.lazy) {
      for (var i = 0; i < count; i++) {
        _mountedIndices.add(i);
      }
    }
    for (final i in widget.eagerIndices) {
      if (i >= 0 && i < count) {
        _mountedIndices.add(i);
      }
    }
    if (widget.index >= 0 && widget.index < count) {
      final isNew = !_mountedIndices.contains(widget.index);
      _mountedIndices.add(widget.index);
      _freshlyMountedIndex = (animateIfNew && isNew) ? widget.index : null;
    } else {
      _freshlyMountedIndex = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncMountedIndices(animateIfNew: false);
  }

  @override
  void didUpdateWidget(PadaroAnimatedTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMountedIndices(animateIfNew: widget.index != oldWidget.index);
  }

  @override
  Widget build(BuildContext context) {
    final duration = PadaroMotion.of(context, PadaroMotion.medium);
    final count = _count;

    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < count; i++)
          if (_mountedIndices.contains(i))
            _AnimatedTabPane(
              key: ValueKey<int>(i),
              active: i == widget.index,
              duration: duration,
              animateOnMount: i == _freshlyMountedIndex,
              child: widget.itemBuilder != null
                  ? widget.itemBuilder!(context, i)
                  : widget.children![i],
            ),
      ],
    );
  }
}

class _AnimatedTabPane extends StatefulWidget {
  const _AnimatedTabPane({
    super.key,
    required this.active,
    required this.duration,
    this.animateOnMount = false,
    required this.child,
  });

  final bool active;
  final Duration duration;
  final bool animateOnMount;
  final Widget child;

  @override
  State<_AnimatedTabPane> createState() => _AnimatedTabPaneState();
}

class _AnimatedTabPaneState extends State<_AnimatedTabPane>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    final shouldAnimateMount =
        widget.active &&
        widget.animateOnMount &&
        widget.duration != Duration.zero;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: shouldAnimateMount ? 0.0 : (widget.active ? 1.0 : 0.0),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.018),
      end: Offset.zero,
    ).animate(curved);
    if (shouldAnimateMount) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(_AnimatedTabPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (widget.active && !oldWidget.active) {
      if (widget.duration == Duration.zero) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    } else if (!widget.active && oldWidget.active) {
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: !widget.active,
      child: TickerMode(
        enabled: widget.active,
        child: FadeTransition(
          opacity: _opacity,
          child: SlideTransition(position: _slide, child: widget.child),
        ),
      ),
    );
  }
}
