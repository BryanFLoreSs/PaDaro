import 'package:flutter/material.dart';

import 'resident_theme.dart';
import 'resident_ui.dart';

class ResidentAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ResidentAppBar({
    super.key,
    required this.title,
    this.titleWidget,
    this.leading,
    this.actions,
  });

  final String title;
  final Widget? titleWidget;
  final Widget? leading;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    leading: leading,
    titleSpacing: leading == null ? PadaroSpace.lg : 0,
    title:
        titleWidget ??
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge,
        ),
    actions: actions,
  );
}

/// Shared top bar for the Borrowing and Lending heroes: brand, role switch,
/// guide button, then any extra actions. Both modes use this so the header
/// keeps the same layout when the resident switches roles.
class PadaroHeroTopBar extends StatelessWidget {
  const PadaroHeroTopBar({
    super.key,
    required this.mode,
    this.onModeChanged,
    this.borrowingBadgeCount = 0,
    this.lendingBadgeCount = 0,
    this.modeSwitchKey,
    this.onShowGuide,
    this.actions,
    this.onArtwork = false,
  });

  final PadaroRoleMode mode;
  final ValueChanged<PadaroRoleMode>? onModeChanged;
  final int borrowingBadgeCount;
  final int lendingBadgeCount;
  final Key? modeSwitchKey;
  final VoidCallback? onShowGuide;
  final List<Widget>? actions;
  final bool onArtwork;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final trailingActions = <Widget>[
      if (onShowGuide case final showGuide?)
        IconButton(
          onPressed: showGuide,
          tooltip: 'App guide',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.help_outline_rounded),
        ),
      ...?actions,
    ];
    return Row(
      children: [
        const ResidentBrandMark(size: 30),
        const SizedBox(width: PadaroSpace.sm + 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'PaDaro',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: onArtwork ? Colors.white : null,
                  shadows: onArtwork
                      ? const [
                          Shadow(
                            color: Color(0x4D000000),
                            blurRadius: 6,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
              ),
              Text(
                'Equipment rentals',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: onArtwork
                      ? Colors.white.withValues(alpha: 0.9)
                      : colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (onModeChanged case final onChanged?)
          Flexible(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: PadaroRoleModeSwitch(
                  key: modeSwitchKey,
                  mode: mode,
                  onChanged: onChanged,
                  borrowingBadgeCount: borrowingBadgeCount,
                  lendingBadgeCount: lendingBadgeCount,
                  compact: true,
                ),
              ),
            ),
          ),
        if (trailingActions.isNotEmpty)
          onArtwork
              ? IconTheme.merge(
                  data: const IconThemeData(color: Colors.white),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: trailingActions,
                  ),
                )
              : Row(mainAxisSize: MainAxisSize.min, children: trailingActions),
      ],
    );
  }
}

/// The PaDaro "P" plow-furrow mark, matching the launcher icon.
class ResidentBrandMark extends StatelessWidget {
  const ResidentBrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'PaDaro',
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: _BrandMarkPainter()),
    ),
  );
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter();

  // Logo colors stay fixed in light and dark mode, like the launcher icon.
  static const _tile = Color(0xffb84111);
  static const _monogram = Color(0xfffffdf9);
  static const _furrow = Color(0xfff9d5be);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, s, s, Radius.circular(s * 0.28)),
      Paint()..color = _tile,
    );

    final pPath = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(0.25 * s, 0.275 * s)
      ..arcToPoint(
        Offset(0.315 * s, 0.21 * s),
        radius: Radius.circular(0.065 * s),
      )
      ..lineTo(0.56 * s, 0.21 * s)
      ..arcToPoint(
        Offset(0.56 * s, 0.57 * s),
        radius: Radius.circular(0.18 * s),
      )
      ..lineTo(0.38 * s, 0.57 * s)
      ..lineTo(0.38 * s, 0.725 * s)
      ..arcToPoint(
        Offset(0.25 * s, 0.725 * s),
        radius: Radius.circular(0.065 * s),
      )
      ..close()
      ..moveTo(0.38 * s, 0.33 * s)
      ..lineTo(0.55 * s, 0.33 * s)
      ..arcToPoint(
        Offset(0.55 * s, 0.45 * s),
        radius: Radius.circular(0.06 * s),
      )
      ..lineTo(0.38 * s, 0.45 * s)
      ..close();
    canvas.drawPath(pPath, Paint()..color = _monogram);

    final furrowPaint = Paint()
      ..color = _furrow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.065 * s
      ..strokeCap = StrokeCap.round;

    final upperFurrow = Path()
      ..moveTo(0.47 * s, 0.67 * s)
      ..quadraticBezierTo(0.60 * s, 0.615 * s, 0.73 * s, 0.64 * s);
    canvas.drawPath(upperFurrow, furrowPaint);

    final lowerFurrow = Path()
      ..moveTo(0.47 * s, 0.76 * s)
      ..quadraticBezierTo(0.57 * s, 0.715 * s, 0.67 * s, 0.735 * s);
    canvas.drawPath(lowerFurrow, furrowPaint);
  }

  @override
  bool shouldRepaint(_BrandMarkPainter oldDelegate) => false;
}

class ResidentBarSurface extends StatelessWidget {
  const ResidentBarSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.85)),
        ),
        boxShadow: PadaroShadows.bottomBar(colors),
      ),
      child: child,
    );
  }
}
