import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'resident_theme.dart';

/// A small status label with an icon, so meaning never depends on color alone.
class PadaroStatusChip extends StatelessWidget {
  const PadaroStatusChip({
    super.key,
    required this.label,
    this.tone = PadaroTone.neutral,
    this.icon,
  });

  final String label;
  final PadaroTone tone;
  final IconData? icon;

  static IconData defaultIcon(PadaroTone tone) => switch (tone) {
    PadaroTone.neutral => Icons.circle_outlined,
    PadaroTone.success => Icons.check_circle_outline,
    PadaroTone.attention => Icons.schedule,
    PadaroTone.danger => Icons.error_outline,
    PadaroTone.info => Icons.info_outline,
  };

  @override
  Widget build(BuildContext context) {
    final status = PadaroStatusColors.of(context);
    final foreground = status.foreground[tone]!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: status.background[tone],
        borderRadius: BorderRadius.circular(PadaroRadius.pill),
        border: Border.all(color: foreground.withValues(alpha: 0.16)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.md,
          vertical: PadaroSpace.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon ?? defaultIcon(tone), size: 14, color: foreground),
            const SizedBox(width: PadaroSpace.xs),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A centered empty, error, or info state with an optional action.
class PadaroStateMessage extends StatelessWidget {
  const PadaroStateMessage({
    super.key,
    required this.icon,
    required this.message,
    this.title,
    this.actionLabel,
    this.onAction,
    this.tone = PadaroTone.neutral,
  });

  final IconData icon;
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final PadaroTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = PadaroStatusColors.of(context);
    final content = Padding(
      padding: const EdgeInsets.all(PadaroSpace.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Semantics(
          liveRegion: tone == PadaroTone.danger,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: status.background[tone],
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: status.foreground[tone]!.withValues(alpha: 0.16),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(PadaroSpace.lg),
                  child: Icon(icon, size: 32, color: status.foreground[tone]),
                ),
              ),
              const SizedBox(height: PadaroSpace.lg),
              if (title case final title?) ...[
                Text(
                  title,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: PadaroSpace.xs),
              ],
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (actionLabel case final label? when onAction != null) ...[
                const SizedBox(height: PadaroSpace.lg),
                OutlinedButton(onPressed: onAction, child: Text(label)),
              ],
            ],
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.hasBoundedHeight
          ? Center(child: SingleChildScrollView(child: content))
          : Center(child: content),
    );
  }
}

/// A section heading used inside scrolling screens.
class PadaroSectionHeader extends StatelessWidget {
  const PadaroSectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    if (trailing == null) {
      return Padding(
        padding: const EdgeInsets.only(
          top: PadaroSpace.lg,
          bottom: PadaroSpace.sm,
        ),
        child: heading,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(
        top: PadaroSpace.lg,
        bottom: PadaroSpace.sm,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stack =
              MediaQuery.textScalerOf(context).scale(1) >= 1.35 ||
              constraints.maxWidth < 280;
          if (stack) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading,
                const SizedBox(height: PadaroSpace.sm),
                trailing!,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: heading),
              const SizedBox(width: PadaroSpace.sm),
              trailing!,
            ],
          );
        },
      ),
    );
  }
}

/// An accessible inline error banner with an icon, tinted danger background,
/// and live-region announcement so errors never rely on color alone.
class PadaroErrorBanner extends StatelessWidget {
  const PadaroErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = PadaroStatusColors.of(context);
    final foreground = status.foreground[PadaroTone.danger]!;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(PadaroSpace.md),
        decoration: BoxDecoration(
          color: status.background[PadaroTone.danger],
          borderRadius: BorderRadius.circular(PadaroRadius.md),
          border: Border.all(color: foreground.withValues(alpha: 0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 18, color: foreground),
            const SizedBox(width: PadaroSpace.sm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders a card title beside a status badge, stacking them when space is tight
/// or system text scaling is enlarged to avoid horizontal overflow.
class PadaroTitleStatusHeader extends StatelessWidget {
  const PadaroTitleStatusHeader({
    super.key,
    required this.title,
    required this.status,
  });

  final Widget title;
  final Widget status;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final stackHeader =
          MediaQuery.textScalerOf(context).scale(1) >= 1.35 ||
          constraints.maxWidth < 260;
      if (stackHeader) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            status,
            const SizedBox(height: PadaroSpace.xs),
            title,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: title),
          const SizedBox(width: PadaroSpace.sm),
          status,
        ],
      );
    },
  );
}

/// Renders a child steadily without layout-shifting slide/stagger motion.
class PadaroFadeSlideIn extends StatelessWidget {
  const PadaroFadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) => child;
}

/// Shrinks a tappable child slightly while pressed, then springs back.
class PadaroPressScale extends StatefulWidget {
  const PadaroPressScale({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<PadaroPressScale> createState() => _PadaroPressScaleState();
}

class _PadaroPressScaleState extends State<PadaroPressScale> {
  bool _pressed = false;

  void _set(bool pressed) {
    if (widget.enabled && pressed != _pressed) {
      setState(() => _pressed = pressed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = PadaroMotion.of(context, PadaroMotion.quick);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: (_pressed && duration != Duration.zero) ? 0.97 : 1,
        duration: duration,
        curve: _pressed ? PadaroMotion.exit : PadaroMotion.enter,
        child: widget.child,
      ),
    );
  }
}

/// One step in a [PadaroStepProgress].
class PadaroStep {
  const PadaroStep(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// A determinate progress bar with labelled steps, for multi-step waits such
/// as signing in. The current step is announced to screen readers.
class PadaroStepProgress extends StatelessWidget {
  const PadaroStepProgress({
    super.key,
    required this.steps,
    required this.current,
    this.failed = false,
  });

  final List<PadaroStep> steps;

  /// Index of the active step. `steps.length` means every step is done.
  final int current;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = PadaroStatusColors.of(context);
    final done = current >= steps.length;
    final value = done ? 1.0 : (current + 0.5) / steps.length;
    final color = failed
        ? status.foreground[PadaroTone.danger]!
        : done
        ? status.foreground[PadaroTone.success]!
        : theme.colorScheme.primary;
    final step = steps[current.clamp(0, steps.length - 1)];
    final label = failed
        ? 'Stopped at: ${step.label}'
        : done
        ? 'Done'
        : '${step.label} (step ${current + 1} of ${steps.length})';
    return Semantics(
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: value),
              duration: PadaroMotion.of(context, PadaroMotion.slow),
              curve: PadaroMotion.enter,
              builder: (context, value, _) => ClipRRect(
                borderRadius: BorderRadius.circular(PadaroRadius.pill),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  color: color,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(height: PadaroSpace.sm),
            AnimatedSwitcher(
              duration: PadaroMotion.of(context, PadaroMotion.medium),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.3),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: Row(
                key: ValueKey(label),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      failed
                          ? Icons.error_outline
                          : done
                          ? Icons.check_circle
                          : step.icon,
                      size: 18,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: PadaroSpace.sm),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps form layouts stationary when validation errors appear (no shake).
class PadaroShake extends StatelessWidget {
  const PadaroShake({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A check mark that pops in, for completed actions.
class PadaroSuccessCheck extends StatelessWidget {
  const PadaroSuccessCheck({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final status = PadaroStatusColors.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: PadaroMotion.of(context, PadaroMotion.slow),
      curve: PadaroMotion.emphasized,
      builder: (context, value, child) =>
          Transform.scale(scale: value, child: child),
      child: Semantics(
        label: 'Success',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: status.background[PadaroTone.success],
            shape: BoxShape.circle,
          ),
          child: Padding(
            padding: EdgeInsets.all(size * 0.2),
            child: Icon(
              Icons.check_rounded,
              size: size * 0.6,
              color: status.foreground[PadaroTone.success],
            ),
          ),
        ),
      ),
    );
  }
}

/// Active resident workspace mode (Airbnb-style role switch).
enum PadaroRoleMode { borrowing, lending }

/// Returns a warm time-of-day greeting for the resident hero header.
String padaroTimeGreeting({String? fullName, DateTime? now}) {
  final hour = (now ?? DateTime.now()).hour;
  final prefix = hour >= 5 && hour < 12
      ? 'Good morning'
      : hour >= 12 && hour < 18
      ? 'Good afternoon'
      : 'Good evening';
  final trimmed = fullName?.trim() ?? '';
  if (trimmed.isEmpty) return '$prefix!';
  final first = trimmed.split(RegExp(r'\s+')).first;
  return '$prefix, $first';
}

/// Segmented pill switch toggling between Renting and Listing modes.
class PadaroRoleModeSwitch extends StatelessWidget {
  const PadaroRoleModeSwitch({
    super.key,
    required this.mode,
    required this.onChanged,
    this.borrowingBadgeCount = 0,
    this.lendingBadgeCount = 0,
    this.compact = false,
  });

  final PadaroRoleMode mode;
  final ValueChanged<PadaroRoleMode> onChanged;
  final int borrowingBadgeCount;
  final int lendingBadgeCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final duration = PadaroMotion.of(context, PadaroMotion.quick);

    final trackBg = isDark
        ? colors.surfaceContainerHigh
        : colors.surface.withValues(alpha: 0.92);
    final trackBorder = colors.outlineVariant.withValues(alpha: 0.9);

    Widget buildSegment({
      required PadaroRoleMode value,
      required String label,
      required IconData icon,
      required int badgeCount,
    }) {
      final selected = mode == value;
      final fg = selected ? colors.onPrimary : colors.onSurfaceVariant;
      final showBadge = !selected && badgeCount > 0;

      return Semantics(
        button: true,
        selected: selected,
        label: showBadge
            ? '$label mode, $badgeCount needing action'
            : '$label mode',
        child: InkWell(
          onTap: () {
            if (!selected) {
              HapticFeedback.selectionClick();
              onChanged(value);
            }
          },
          borderRadius: BorderRadius.circular(PadaroRadius.pill),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(
              minHeight:
                  PadaroControlHeight.standard - (PadaroSpace.xs * 2) - 2,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? PadaroSpace.md : PadaroSpace.lg,
              vertical: PadaroSpace.xs,
            ),
            decoration: BoxDecoration(
              color: selected ? colors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(PadaroRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (!compact) ...[
                  Icon(icon, size: 15, color: fg),
                  const SizedBox(width: PadaroSpace.sm),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontSize: compact ? 12 : 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
                if (showBadge) ...[
                  const SizedBox(width: PadaroSpace.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: colors.tertiary,
                      borderRadius: BorderRadius.circular(PadaroRadius.pill),
                    ),
                    child: Text(
                      badgeCount > 9 ? '9+' : '$badgeCount',
                      style: PadaroTextStyles.numeric(
                        theme.textTheme.labelSmall?.copyWith(
                          color: colors.onTertiary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(PadaroSpace.xs),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(PadaroRadius.pill),
        border: Border.all(color: trackBorder),
        boxShadow: compact ? const [] : PadaroShadows.card(colors),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: buildSegment(
              value: PadaroRoleMode.borrowing,
              label: 'Renting',
              icon: Icons.explore_outlined,
              badgeCount: borrowingBadgeCount,
            ),
          ),
          Flexible(
            child: buildSegment(
              value: PadaroRoleMode.lending,
              label: 'Listing',
              icon: Icons.agriculture_outlined,
              badgeCount: lendingBadgeCount,
            ),
          ),
        ],
      ),
    );
  }
}

/// Visual palette for [PadaroExploreHero] to distinguish Borrowing vs Lending.
enum PadaroHeroTone { borrowing, lending }

/// Atmospheric hero header with a floating search pill overlapping the rounded
/// content sheet below.
class PadaroExploreHero extends StatelessWidget {
  const PadaroExploreHero({
    super.key,
    required this.title,
    required this.subtitle,
    required this.searchBar,
    this.topInset = 0,
    this.topBar,
    this.locationChip,
    this.modeSwitch,
    this.subtitleAction,
    this.dense = false,
    this.tone = PadaroHeroTone.borrowing,
    this.backgroundArtAsset,
    this.darkBackgroundArtAsset,
    this.heightFraction,
  });

  final String title;
  final String subtitle;
  final Widget searchBar;
  final double topInset;
  final Widget? topBar;
  final Widget? locationChip;
  final Widget? modeSwitch;
  final Widget? subtitleAction;
  final bool dense;
  final PadaroHeroTone tone;
  final String? backgroundArtAsset;
  final String? darkBackgroundArtAsset;
  final double? heightFraction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final headerBg = colors.surface;
    final headerBorder = colors.outlineVariant;
    final isDark = theme.brightness == Brightness.dark;
    final resolvedArtAsset = isDark
        ? (darkBackgroundArtAsset ?? backgroundArtAsset)
        : backgroundArtAsset;
    final hasArt = resolvedArtAsset != null;

    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final compact =
        textScale >= 1.35 || MediaQuery.sizeOf(context).height <= 740;
    final useDense = dense || compact;
    final extraScalePadding =
        (textScale - 1.0).clamp(0.0, 2.0) * PadaroSpace.xl;
    final topPad = useDense ? PadaroSpace.xs : PadaroSpace.sm;
    final topBarGap = useDense ? PadaroSpace.sm : PadaroSpace.md;
    final sheetLipHeight = useDense ? 22.0 : 28.0;
    final gradientBottomPad = dense
        ? (subtitleAction != null ? 36.0 : 40.0)
        : (compact
              ? PadaroSpace.xl + PadaroSpace.sm
              : PadaroSpace.xxl + PadaroSpace.md);

    final double? targetHeight = heightFraction != null
        ? MediaQuery.sizeOf(context).height * heightFraction!
        : null;

    final titleWidget = Semantics(
      header: true,
      child: Text(
        title,
        textAlign: TextAlign.start,
        style:
            (useDense
                    ? theme.textTheme.titleLarge
                    : theme.textTheme.headlineMedium)
                ?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: hasArt ? Colors.white : colors.onSurface,
                  shadows: hasArt
                      ? const [
                          Shadow(
                            color: Color(0x59000000),
                            blurRadius: 8,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
      ),
    );

    final subtitleColor = hasArt
        ? Colors.white.withValues(alpha: 0.92)
        : colors.onSurfaceVariant;

    final bottomContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        titleWidget,
        if (subtitleAction case final action?)
          LayoutBuilder(
            builder: (context, constraints) {
              final subtitleStyle = theme.textTheme.bodyMedium?.copyWith(
                color: subtitleColor,
              );
              if (textScale >= 1.35 || constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: PadaroSpace.xs),
                    Text(
                      subtitle,
                      textAlign: TextAlign.start,
                      style: subtitleStyle,
                    ),
                    const SizedBox(height: PadaroSpace.xs),
                    action,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: subtitleStyle,
                    ),
                  ),
                  const SizedBox(width: PadaroSpace.sm),
                  action,
                ],
              );
            },
          )
        else if (!compact || hasArt) ...[
          const SizedBox(height: PadaroSpace.xs),
          Text(
            subtitle,
            textAlign: TextAlign.start,
            style: theme.textTheme.bodyMedium?.copyWith(color: subtitleColor),
          ),
        ],
        if (modeSwitch case final switcher?) ...[
          SizedBox(height: useDense ? PadaroSpace.sm : PadaroSpace.md),
          switcher,
        ],
      ],
    );

    final headerChildren = <Widget>[
      ?topBar,
      if (locationChip case final chip?) ...[
        if (topBar != null) const SizedBox(height: PadaroSpace.xs),
        chip,
        SizedBox(height: useDense ? PadaroSpace.xs : PadaroSpace.sm),
      ] else if (topBar != null)
        SizedBox(height: topBarGap),
      bottomContent,
    ];

    final Widget heroBody = hasArt
        ? Stack(
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Image.asset(
                    resolvedArtAsset,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    errorBuilder: (_, _, _) => const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [forest, forestDeep],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.28, 0.56, 1.0],
                      colors: [
                        const Color(0x80141312),
                        const Color(0x14141312),
                        const Color(0x1A141312),
                        Color(isDark ? 0xCC141312 : 0xB8141312),
                      ],
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: targetHeight ?? 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: headerBorder)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      PadaroSpace.lg,
                      topInset + topPad,
                      PadaroSpace.lg,
                      gradientBottomPad + sheetLipHeight + extraScalePadding,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: headerChildren,
                    ),
                  ),
                ),
              ),
            ],
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              color: headerBg,
              border: Border(bottom: BorderSide(color: headerBorder)),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                PadaroSpace.lg,
                topInset + topPad,
                PadaroSpace.lg,
                gradientBottomPad + sheetLipHeight + extraScalePadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: headerChildren,
              ),
            ),
          );

    final result = Stack(
      clipBehavior: Clip.none,
      children: [
        heroBody,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            height: sheetLipHeight,
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(PadaroRadius.xl),
              ),
            ),
          ),
        ),
        Positioned(
          left: PadaroSpace.lg,
          right: PadaroSpace.lg,
          bottom: 2,
          child: searchBar,
        ),
      ],
    );

    if (!hasArt) return result;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: result,
    );
  }
}

/// Pill-shaped floating search input with a circular trailing action button.
class PadaroFloatingSearchBar extends StatelessWidget {
  const PadaroFloatingSearchBar({
    super.key,
    required this.controller,
    this.hintText = 'Search equipment',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.onFilterTap,
    this.filterTooltip = 'Filter by dates',
    this.hasActiveFilter = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final VoidCallback? onFilterTap;
  final String filterTooltip;
  final bool hasActiveFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(PadaroRadius.pill),
        border: Border.all(
          color: hasActiveFilter
              ? colors.primary.withValues(alpha: 0.45)
              : colors.outlineVariant.withValues(alpha: 0.85),
        ),
        boxShadow: PadaroShadows.floating(colors),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.sm,
          vertical: PadaroSpace.xs,
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Search',
              onPressed: () => onSubmitted?.call(controller.text),
              icon: Icon(Icons.search_rounded, color: colors.onSurfaceVariant),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.search,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                decoration: InputDecoration(
                  hintText: hintText,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: false,
                  constraints: const BoxConstraints(minHeight: 48),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: PadaroSpace.md,
                  ),
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return IconButton(
                  tooltip: 'Clear search',
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 20),
                );
              },
            ),
            if (onFilterTap != null)
              Semantics(
                button: true,
                selected: hasActiveFilter,
                label: hasActiveFilter
                    ? '$filterTooltip (active)'
                    : filterTooltip,
                excludeSemantics: true,
                child: Tooltip(
                  message: filterTooltip,
                  child: Material(
                    color: hasActiveFilter
                        ? colors.primaryContainer
                        : colors.surfaceContainerLow,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onFilterTap,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(
                          filterTooltip.toLowerCase().contains('date')
                              ? Icons.calendar_month_outlined
                              : Icons.tune_rounded,
                          size: 20,
                          color: hasActiveFilter
                              ? colors.onPrimaryContainer
                              : colors.onSurface,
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

/// Persistent floating bottom-center Map navigation pill for Explore.
///
/// Separates map-view navigation from filter chips and stays reachable in the
/// thumb zone above [PadaroFloatingNavBar] while scrolling.
class PadaroFloatingMapButton extends StatelessWidget {
  const PadaroFloatingMapButton({
    super.key,
    required this.onTap,
    this.label = 'Map',
    this.count,
    this.buttonKey,
  });

  final VoidCallback onTap;
  final String label;
  final int? count;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? colors.primary : colors.inverseSurface;
    final fg = isDark ? colors.onPrimary : colors.onInverseSurface;
    final badgeBg = fg.withValues(alpha: 0.16);
    final hasCount = count != null && count! > 0;

    return PadaroPressScale(
      child: Semantics(
        button: true,
        label: hasCount ? '$label, $count pinned listings' : label,
        excludeSemantics: true,
        child: DecoratedBox(
          key: buttonKey,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(PadaroRadius.pill),
            border: Border.all(
              color: isDark
                  ? colors.primary
                  : colors.outlineVariant.withValues(alpha: 0.2),
            ),
            boxShadow: [
              ...PadaroShadows.floating(colors),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.18),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              borderRadius: BorderRadius.circular(PadaroRadius.pill),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PadaroSpace.lg,
                    vertical: PadaroSpace.sm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.map_rounded, size: 18, color: fg),
                      const SizedBox(width: PadaroSpace.sm),
                      Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (hasCount) ...[
                        const SizedBox(width: PadaroSpace.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(
                              PadaroRadius.pill,
                            ),
                          ),
                          child: Text(
                            '$count',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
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

/// Soft mint-sage featured banner highlighting availability and a primary pill CTA.
class PadaroAvailabilityBanner extends StatelessWidget {
  const PadaroAvailabilityBanner({
    super.key,
    required this.headline,
    required this.detail,
    required this.ctaLabel,
    required this.onTapCta,
    this.ctaIcon = Icons.calendar_month_outlined,
  });

  final String headline;
  final String detail;
  final String ctaLabel;
  final VoidCallback onTapCta;
  final IconData ctaIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final bannerColor = colors.surface;

    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final stack = textScale >= 1.35;

    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          headline,
          maxLines: stack ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          maxLines: stack ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );

    final cta = FilledButton.icon(
      onPressed: onTapCta,
      style: PadaroButtonStyles.compactFilled(context),
      icon: Icon(ctaIcon, size: 16),
      label: Text(ctaLabel),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bannerColor,
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.9 : 1.0),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.md,
          vertical: PadaroSpace.sm + 2,
        ),
        child: stack
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  copy,
                  const SizedBox(height: PadaroSpace.sm),
                  cta,
                ],
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(PadaroRadius.md),
                      ),
                      child: Icon(
                        Icons.date_range_rounded,
                        size: 18,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: PadaroSpace.md),
                    Expanded(child: copy),
                    const SizedBox(width: PadaroSpace.sm),
                    cta,
                  ],
                ),
              ),
      ),
    );
  }
}

/// Circular category quick-filter item with an icon and centered label.
class PadaroCategoryCircle extends StatelessWidget {
  const PadaroCategoryCircle({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PadaroRadius.md),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 64 * textScale,
            maxWidth: 88 * textScale,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PadaroSpace.xs,
              vertical: PadaroSpace.xs,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: PadaroMotion.of(context, PadaroMotion.quick),
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? colors.primaryContainer : colors.surface,
                    border: Border.all(
                      color: selected
                          ? colors.primary
                          : colors.outlineVariant.withValues(alpha: 0.7),
                      width: selected ? 2 : 1,
                    ),
                    boxShadow: PadaroShadows.card(colors),
                  ),
                  child: Icon(
                    icon,
                    size: 21,
                    color: selected
                        ? colors.onPrimaryContainer
                        : colors.primary,
                  ),
                ),
                const SizedBox(height: PadaroSpace.xs),
                Text(
                  label,
                  maxLines: 2,
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: selected ? colors.primary : colors.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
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

/// One metric entry inside [PadaroMetricRow].
class PadaroMetricItem {
  const PadaroMetricItem({
    required this.label,
    required this.value,
    this.valueColor,
    this.onTap,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback? onTap;
}

/// Unified horizontal summary bar with hairline dividers, replacing separate
/// squat stat cards across Profile and My Listings.
class PadaroMetricRow extends StatelessWidget {
  const PadaroMetricRow({super.key, required this.items});

  final List<PadaroMetricItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.85),
        ),
        boxShadow: PadaroShadows.card(colors),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    indent: 14,
                    endIndent: 14,
                    color: colors.outlineVariant.withValues(alpha: 0.6),
                  ),
                Expanded(child: _buildMetricCell(context, items[i])),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCell(BuildContext context, PadaroMetricItem item) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final content = MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: PadaroSpace.md,
          horizontal: PadaroSpace.sm,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              item.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: item.valueColor ?? colors.onSurface,
                height: 1.1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: PadaroSpace.xs),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
    if (item.onTap == null) return content;
    return InkWell(onTap: item.onTap, child: content);
  }
}

/// Shared pill-shaped search bar matching Explore's floating search control.
class PadaroSearchBar extends StatelessWidget {
  const PadaroSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    this.semanticLabel,
    this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final String? semanticLabel;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasText = controller.text.isNotEmpty;

    return Semantics(
      textField: true,
      label: semanticLabel ?? hintText,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(PadaroRadius.pill),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.85),
          ),
          boxShadow: PadaroShadows.card(colors),
        ),
        child: TextField(
          controller: controller,
          textInputAction: TextInputAction.search,
          onChanged: onChanged,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: PadaroSpace.lg,
              vertical: PadaroSpace.md,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
            suffixIcon: !hasText
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      controller.clear();
                      onClear?.call();
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Shared wrapping filter chip bar so filter pills never clip at screen edges.
class PadaroFilterBar extends StatelessWidget {
  const PadaroFilterBar({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.spacing = PadaroSpace.sm,
    this.runSpacing,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final double? runSpacing;

  @override
  Widget build(BuildContext context) {
    final effectiveRunSpacing =
        runSpacing ??
        (MediaQuery.textScalerOf(context).scale(1) > 1.5
            ? PadaroSpace.sm
            : PadaroSpace.sm);
    final wrap = Wrap(
      spacing: spacing,
      runSpacing: effectiveRunSpacing,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
    if (padding == EdgeInsets.zero) return wrap;
    return Padding(padding: padding, child: wrap);
  }
}

/// Shared pill-shaped filter chip with solid primary active styling and 48dp hit target.
class PadaroFilterChip extends StatelessWidget {
  const PadaroFilterChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.icon,
    this.trailingIcon,
    this.onClear,
    this.clearTooltip = 'Clear filter',
    this.isEmpty = false,
    this.semanticLabel,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final IconData? trailingIcon;
  final VoidCallback? onClear;
  final String clearTooltip;
  final bool isEmpty;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bg = selected ? colors.primary : colors.surface;
    final fg = selected ? colors.onPrimary : colors.onSurfaceVariant;
    final border = selected
        ? colors.primary
        : colors.outlineVariant.withValues(alpha: isEmpty ? 0.55 : 0.9);

    final pill = AnimatedContainer(
      duration: PadaroMotion.of(context, PadaroMotion.quick),
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(
        minWidth: PadaroControlHeight.standard,
        minHeight: PadaroControlHeight.standard,
      ),
      padding: EdgeInsets.fromLTRB(
        PadaroSpace.md,
        PadaroSpace.sm,
        onClear != null ? PadaroSpace.sm : PadaroSpace.md,
        PadaroSpace.sm,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(PadaroRadius.pill),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: PadaroSpace.sm),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: fg,
                fontWeight: selected
                    ? FontWeight.w700
                    : isEmpty
                    ? FontWeight.w500
                    : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (trailingIcon != null) ...[
            const SizedBox(width: PadaroSpace.xs),
            Icon(trailingIcon, size: 17, color: fg),
          ],
          if (onClear != null) ...[
            const SizedBox(width: PadaroSpace.xs),
            Tooltip(
              message: clearTooltip,
              child: InkResponse(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onClear!();
                },
                radius: 18,
                child: Padding(
                  padding: const EdgeInsets.all(PadaroSpace.xs),
                  child: Icon(Icons.close_rounded, size: 16, color: fg),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return pill;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(PadaroRadius.pill),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap!();
          },
          child: pill,
        ),
      ),
    );
  }
}

/// One tab item inside [PadaroSegmentedNav].
@immutable
class PadaroNavSegment<T> {
  const PadaroNavSegment({
    required this.value,
    required this.label,
    this.count,
    this.semanticLabel,
  });

  final T value;
  final String label;
  final int? count;
  final String? semanticLabel;
}

/// Full-width segmented navigation bar with compact count badges.
///
/// Keeps up to 4 tabs on a single equal-width row at standard phone widths,
/// and falls back to horizontal scrolling for 5+ tabs, narrow widths, or
/// enlarged accessibility text scales.
class PadaroSegmentedNav<T> extends StatelessWidget {
  const PadaroSegmentedNav({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.padding = EdgeInsets.zero,
  });

  final List<PadaroNavSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final duration = PadaroMotion.of(context, PadaroMotion.quick);
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final trackBg = isDark
        ? colors.surfaceContainerHigh
        : colors.surfaceContainer;
    final trackBorder = colors.outlineVariant.withValues(alpha: 0.9);

    final control = LayoutBuilder(
      builder: (context, constraints) {
        final canFitEqual =
            segments.length <= 4 &&
            textScale <= 1.2 &&
            constraints.maxWidth >= segments.length * 76.0;

        Widget buildSegment(PadaroNavSegment<T> segment) {
          final isSelected = segment.value == selected;
          final fg = isSelected ? colors.onPrimary : colors.onSurfaceVariant;
          final badgeBg = isSelected
              ? colors.onPrimary.withValues(alpha: 0.16)
              : colors.surface;
          final effectiveSemantics =
              segment.semanticLabel ??
              (segment.count != null
                  ? '${segment.label} (${segment.count})'
                  : segment.label);

          final content = AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: canFitEqual ? PadaroSpace.xs : PadaroSpace.md,
              vertical: PadaroSpace.xs,
            ),
            decoration: BoxDecoration(
              color: isSelected ? colors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(PadaroRadius.md),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: segment.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                  ),
                  if (segment.count != null)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Container(
                        margin: const EdgeInsets.only(left: PadaroSpace.xs),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(
                            PadaroRadius.pill,
                          ),
                        ),
                        child: Text(
                          '${segment.count}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: fg,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          );

          final interactive = Semantics(
            button: true,
            selected: isSelected,
            label: effectiveSemantics,
            excludeSemantics: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(PadaroRadius.md),
                onTap: () {
                  if (!isSelected) {
                    HapticFeedback.selectionClick();
                    onChanged(segment.value);
                  }
                },
                child: content,
              ),
            ),
          );

          return canFitEqual ? Expanded(child: interactive) : interactive;
        }

        final row = Row(
          mainAxisSize: canFitEqual ? MainAxisSize.max : MainAxisSize.min,
          children: [for (final segment in segments) buildSegment(segment)],
        );

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(PadaroSpace.xs),
          decoration: BoxDecoration(
            color: trackBg,
            borderRadius: BorderRadius.circular(PadaroRadius.lg),
            border: Border.all(color: trackBorder),
          ),
          child: canFitEqual
              ? row
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: row,
                ),
        );
      },
    );

    if (padding == EdgeInsets.zero) return control;
    return Padding(padding: padding, child: control);
  }
}
