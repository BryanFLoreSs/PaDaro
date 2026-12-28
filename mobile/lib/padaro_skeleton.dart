import 'package:flutter/material.dart';

import 'resident_theme.dart';

/// Sweeps a soft highlight across its [child]'s skeleton shapes.
///
/// Wrap a whole placeholder layout in one [PadaroShimmer] so every shape
/// shimmers in sync. Under reduced motion the shapes stay still.
class PadaroShimmer extends StatefulWidget {
  const PadaroShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<PadaroShimmer> createState() => _PadaroShimmerState();
}

class _PadaroShimmerState extends State<PadaroShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A translucent band blended over the shapes, so card frames and bones
    // keep their own colours and only the sweep moves.
    final isDark = Theme.of(context).colorScheme.brightness == Brightness.dark;
    final base = Colors.white.withValues(alpha: 0);
    final highlight = Colors.white.withValues(alpha: isDark ? 0.07 : 0.55);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [base, highlight, base],
          stops: const [0.35, 0.5, 0.65],
          transform: _SlideGradient(_controller.value),
        ).createShader(bounds),
        child: child,
      ),
    );
  }
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.t);

  final double t;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (t * 2 - 1), 0, 0);
}

/// One skeleton shape. Put it inside a [PadaroShimmer].
class PadaroSkeletonBox extends StatelessWidget {
  const PadaroSkeletonBox({
    super.key,
    this.width,
    this.height = 12,
    this.radius = PadaroRadius.sm,
  });

  /// A circle of [size], for avatars and icons.
  const PadaroSkeletonBox.circle({super.key, required double size})
    : width = size,
      height = size,
      radius = PadaroRadius.pill;

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Labels a placeholder layout for screen readers and hides its shapes.
class _SkeletonSemantics extends StatelessWidget {
  const _SkeletonSemantics({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    liveRegion: true,
    child: ExcludeSemantics(child: PadaroShimmer(child: child)),
  );
}

/// The shapes skeleton lists can take, matched to the real content.
enum PadaroSkeletonStyle {
  /// Tall cards with a thumbnail, title, and detail lines (requests, listings).
  card,

  /// Compact rows with a leading circle and two lines (notifications, wallet).
  row,

  /// Alternating chat bubbles.
  chat,
}

/// A shimmering placeholder list shown while data loads.
///
/// When [scrollable] is true it is a [ListView] that still supports
/// pull-to-refresh; otherwise it is a plain [Column] for embedding in an
/// existing scroll view.
class PadaroSkeletonList extends StatelessWidget {
  const PadaroSkeletonList({
    super.key,
    this.style = PadaroSkeletonStyle.card,
    this.count = 4,
    this.label = 'Loading',
    this.padding = const EdgeInsets.all(PadaroSpace.lg),
    this.scrollable = true,
  });

  final PadaroSkeletonStyle style;
  final int count;
  final String label;
  final EdgeInsetsGeometry padding;
  final bool scrollable;

  Widget _item(int index) => switch (style) {
    PadaroSkeletonStyle.card => const _CardSkeleton(),
    PadaroSkeletonStyle.row => const _RowSkeleton(),
    PadaroSkeletonStyle.chat => _ChatSkeleton(mine: index.isOdd),
  };

  double get _gap => switch (style) {
    PadaroSkeletonStyle.card => PadaroSpace.md,
    PadaroSkeletonStyle.row => PadaroSpace.sm,
    PadaroSkeletonStyle.chat => PadaroSpace.md,
  };

  @override
  Widget build(BuildContext context) {
    final items = [
      for (var i = 0; i < count; i++) ...[
        if (i > 0) SizedBox(height: _gap),
        _item(i),
      ],
    ];
    final body = scrollable
        ? ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: padding,
            children: items,
          )
        : Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: items,
            ),
          );
    return _SkeletonSemantics(label: label, child: body);
  }
}

/// A shimmering grid of equipment-card placeholders.
class PadaroSkeletonGrid extends StatelessWidget {
  const PadaroSkeletonGrid({
    super.key,
    this.count = 4,
    this.label = 'Loading equipment',
    this.padding = const EdgeInsets.all(PadaroSpace.lg),
  });

  final int count;
  final String label;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final cardExtent =
        264.0 + (textScale > 1.0 ? (textScale - 1.0) * 124.0 : 0.0);
    return _SkeletonSemantics(
      label: label,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          mainAxisSpacing: PadaroSpace.md,
          crossAxisSpacing: PadaroSpace.md,
          mainAxisExtent: cardExtent,
        ),
        itemCount: count,
        itemBuilder: (context, index) => const _GridCardSkeleton(),
      ),
    );
  }
}

/// A shimmering block for a photo that is still downloading.
class PadaroSkeletonImage extends StatelessWidget {
  const PadaroSkeletonImage({super.key, this.radius = 0});

  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: PadaroShimmer(
      child: SizedBox.expand(child: PadaroSkeletonBox(radius: radius)),
    ),
  );
}

class _SkeletonCardFrame extends StatelessWidget {
  const _SkeletonCardFrame({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: padding ?? const EdgeInsets.all(PadaroSpace.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: child,
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => const _SkeletonCardFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PadaroSkeletonBox(width: 160, height: 12),
        SizedBox(height: PadaroSpace.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PadaroSkeletonBox(width: 64, height: 64, radius: PadaroRadius.md),
            SizedBox(width: PadaroSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PadaroSkeletonBox(width: 140, height: 16),
                  SizedBox(height: PadaroSpace.sm),
                  PadaroSkeletonBox(width: 110, height: 12),
                  SizedBox(height: PadaroSpace.sm),
                  PadaroSkeletonBox(height: 12),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: PadaroSpace.md),
        PadaroSkeletonBox(height: 40, radius: PadaroRadius.pill),
      ],
    ),
  );
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) => const _SkeletonCardFrame(
    padding: EdgeInsets.all(PadaroSpace.md),
    child: Row(
      children: [
        PadaroSkeletonBox.circle(size: 40),
        SizedBox(width: PadaroSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PadaroSkeletonBox(width: 150, height: 14),
              SizedBox(height: PadaroSpace.sm),
              PadaroSkeletonBox(height: 12),
            ],
          ),
        ),
        SizedBox(width: PadaroSpace.md),
        PadaroSkeletonBox(width: 40, height: 12),
      ],
    ),
  );
}

class _ChatSkeleton extends StatelessWidget {
  const _ChatSkeleton({required this.mine});

  final bool mine;

  @override
  Widget build(BuildContext context) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: mine ? 0.55 : 0.7,
      child: const PadaroSkeletonBox(height: 44, radius: PadaroRadius.lg),
    ),
  );
}

class _GridCardSkeleton extends StatelessWidget {
  const _GridCardSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 1.6, child: PadaroSkeletonBox(radius: 0)),
          Padding(
            padding: EdgeInsets.all(PadaroSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PadaroSkeletonBox(height: 16),
                SizedBox(height: PadaroSpace.sm),
                PadaroSkeletonBox(width: 90, height: 16),
                SizedBox(height: PadaroSpace.sm),
                PadaroSkeletonBox(width: 120, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cross-fades smoothly from a [skeleton] placeholder to loaded [child] content.
///
/// Honors reduced motion via [PadaroMotion.of] so transitions snap immediately
/// when animations are disabled.
class PadaroSkeletonHandover extends StatelessWidget {
  const PadaroSkeletonHandover({
    super.key,
    required this.loading,
    required this.skeleton,
    required this.child,
    this.duration = PadaroMotion.medium,
    this.alignment = Alignment.topCenter,
    this.fit = StackFit.loose,
  });

  /// Expands both the skeleton and loaded content to fill fixed-size slots
  /// such as equipment thumbnails or full-viewport lists.
  const PadaroSkeletonHandover.fill({
    super.key,
    required this.loading,
    required this.skeleton,
    required this.child,
    this.duration = PadaroMotion.medium,
    this.alignment = Alignment.center,
  }) : fit = StackFit.expand;

  final bool loading;
  final Widget skeleton;
  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;
  final StackFit fit;

  @override
  Widget build(BuildContext context) {
    final effectiveDuration = PadaroMotion.of(context, duration);
    if (effectiveDuration == Duration.zero) {
      return loading ? skeleton : child;
    }
    return AnimatedSwitcher(
      duration: effectiveDuration,
      reverseDuration: PadaroMotion.of(context, PadaroMotion.quick),
      switchInCurve: PadaroMotion.enter,
      switchOutCurve: PadaroMotion.exit,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        fit: fit,
        children: [...previousChildren, ?currentChild],
      ),
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: loading
          ? KeyedSubtree(
              key: const ValueKey('padaro-skeleton'),
              child: skeleton,
            )
          : KeyedSubtree(key: const ValueKey('padaro-content'), child: child),
    );
  }
}

/// Fades in a loaded [sliver] after replacing a [skeleton] in a [CustomScrollView].
class PadaroSliverSkeletonHandover extends StatefulWidget {
  const PadaroSliverSkeletonHandover({
    super.key,
    required this.loading,
    required this.skeleton,
    required this.sliver,
    this.duration = PadaroMotion.medium,
  });

  final bool loading;
  final Widget skeleton;
  final Widget sliver;
  final Duration duration;

  @override
  State<PadaroSliverSkeletonHandover> createState() =>
      _PadaroSliverSkeletonHandoverState();
}

class _PadaroSliverSkeletonHandoverState
    extends State<PadaroSliverSkeletonHandover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.loading ? 0.0 : 1.0,
    duration: widget.duration,
  );
  late final CurvedAnimation _opacity = CurvedAnimation(
    parent: _controller,
    curve: PadaroMotion.enter,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
        !widget.loading) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant PadaroSliverSkeletonHandover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loading && !widget.loading) {
      final d = PadaroMotion.of(context, widget.duration);
      if (d == Duration.zero) {
        _controller.value = 1.0;
      } else {
        _controller.duration = d;
        _controller.forward(from: 0.0);
      }
    } else if (!oldWidget.loading && widget.loading) {
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return SliverToBoxAdapter(child: widget.skeleton);
    }
    return SliverFadeTransition(opacity: _opacity, sliver: widget.sliver);
  }
}

/// Fades in a loaded item or state block when replacing a skeleton in a lazy
/// [ListView.builder].
class PadaroHandoverReveal extends StatelessWidget {
  const PadaroHandoverReveal({
    super.key,
    required this.child,
    this.duration = PadaroMotion.medium,
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final effectiveDuration = PadaroMotion.of(context, duration);
    if (effectiveDuration == Duration.zero) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: effectiveDuration,
      curve: PadaroMotion.enter,
      child: child,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
    );
  }
}
