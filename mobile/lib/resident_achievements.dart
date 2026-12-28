import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'resident_theme.dart';

/// A single onboarding milestone quest in the resident's PaDaro Journey.
@immutable
class NeighborQuest {
  const NeighborQuest({
    required this.title,
    required this.xp,
    required this.completed,
    required this.icon,
  });

  final String title;
  final int xp;
  final bool completed;
  final IconData icon;
}

/// An unlockable achievement badge earned through community sharing.
@immutable
class NeighborBadge {
  const NeighborBadge({
    required this.title,
    required this.description,
    required this.icon,
    required this.unlocked,
    required this.accentColor,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool unlocked;
  final Color accentColor;
}

/// Computed gamification snapshot derived from real resident activity.
@immutable
class NeighborProgress {
  const NeighborProgress({
    required this.level,
    required this.levelTitle,
    required this.xp,
    required this.nextLevelXp,
    this.levelFloorXp = 0,
    this.discountPercent = 0,
    this.trustPoints = 0,
    required this.quests,
    required this.badges,
  });

  final int level;
  final String levelTitle;
  final int xp;
  final int nextLevelXp;

  /// XP at which the current level started, so the bar shows progress
  /// within this level rather than lifetime XP.
  final int levelFloorXp;

  /// Per-level percentage discount applied to deposits & rental fees.
  final int discountPercent;

  /// Spendable Trust Points (earned alongside EXP; spending never lowers EXP).
  final int trustPoints;
  final List<NeighborQuest> quests;
  final List<NeighborBadge> badges;

  bool get canPublishPaidRentals => true;
  int get completedQuests => quests.where((q) => q.completed).length;
  int get unlockedBadges => badges.where((b) => b.unlocked).length;
  int get xpToNextLevel => (nextLevelXp - xp).clamp(0, nextLevelXp);
  double get progress {
    final span = nextLevelXp - levelFloorXp;
    if (span <= 0) return 1.0;
    return ((xp - levelFloorXp) / span).clamp(0.0, 1.0);
  }

  /// Canonical level, title, discount percentage, and XP bounds for a given EXP.
  static ({
    int level,
    String levelTitle,
    int discountPercent,
    int floorXp,
    int nextLevelXp,
  })
  tierForXp(int totalXp) {
    if (totalXp >= 500) {
      return (
        level: 4,
        levelTitle: 'PaDaro Champion',
        discountPercent: 15,
        floorXp: 500,
        nextLevelXp: 600,
      );
    }
    if (totalXp >= 350) {
      return (
        level: 3,
        levelTitle: 'Community Builder',
        discountPercent: 10,
        floorXp: 350,
        nextLevelXp: 500,
      );
    }
    if (totalXp >= 150) {
      return (
        level: 2,
        levelTitle: 'Active Member',
        discountPercent: 5,
        floorXp: 150,
        nextLevelXp: 350,
      );
    }
    return (
      level: 1,
      levelTitle: 'New Member',
      discountPercent: 0,
      floorXp: 0,
      nextLevelXp: 150,
    );
  }

  factory NeighborProgress.compute({
    required bool isVerified,
    required int listingsCount,
    required int requestsCount,
    required int completedCount,
    double? averageRating,
    int? persistedXp,
    int? trustPoints,
  }) {
    final quests = [
      NeighborQuest(
        title: 'Verify your ID',
        xp: 50,
        completed: isVerified,
        icon: Icons.verified_user_outlined,
      ),
      NeighborQuest(
        title: 'Rent your first item',
        xp: 100,
        completed: requestsCount > 0,
        icon: Icons.handshake_outlined,
      ),
      NeighborQuest(
        title: 'List your first equipment',
        xp: 100,
        completed: listingsCount > 0,
        icon: Icons.agriculture_outlined,
      ),
      NeighborQuest(
        title: 'Complete an on-time return',
        xp: 150,
        completed: completedCount > 0,
        icon: Icons.task_alt_rounded,
      ),
    ];

    final questXp = quests
        .where((q) => q.completed)
        .fold<int>(0, (sum, q) => sum + q.xp);
    final bonusXp = (listingsCount * 20) + (completedCount * 40);
    final computedXp = questXp + bonusXp;
    final totalXp = persistedXp ?? computedXp;
    final computedTrustPoints =
        (isVerified ? 5 : 0) +
        (requestsCount > 0 ? 5 : 0) +
        (listingsCount > 0 ? 10 : 0) +
        (completedCount > 0 ? 15 : 0) +
        (listingsCount * 2) +
        (completedCount * 5);
    final resolvedTrustPoints = trustPoints ?? computedTrustPoints;

    final tier = tierForXp(totalXp);

    final allQuestsDone = quests.every((q) => q.completed);
    final goodBorrower =
        completedCount > 0 || (averageRating != null && averageRating >= 4.5);

    final badges = [
      NeighborBadge(
        title: 'Verified',
        description: 'Verify your ID.',
        icon: Icons.verified_rounded,
        unlocked: isVerified,
        accentColor: const Color(0xff0f7656),
      ),
      NeighborBadge(
        title: 'First Rental',
        description: 'Send your first rental request.',
        icon: Icons.handshake_rounded,
        unlocked: requestsCount > 0,
        accentColor: const Color(0xff0d7490),
      ),
      NeighborBadge(
        title: 'Equipment Host',
        description: 'Publish your first equipment listing.',
        icon: Icons.agriculture_rounded,
        unlocked: listingsCount > 0,
        accentColor: forest,
      ),
      NeighborBadge(
        title: 'Good Renter',
        description: 'Complete an on-time return or earn a 4.5+ rating.',
        icon: Icons.workspace_premium_rounded,
        unlocked: goodBorrower,
        accentColor: const Color(0xffb45309),
      ),
      NeighborBadge(
        title: 'Trusted Earner',
        description: 'Complete all 4 starter rental milestones.',
        icon: Icons.stars_rounded,
        unlocked: allQuestsDone,
        accentColor: const Color(0xffc2410c),
      ),
      NeighborBadge(
        title: 'Equipment Pro',
        description: 'Keep 3 or more items listed on PaDaro.',
        icon: Icons.emoji_events_rounded,
        unlocked: listingsCount >= 3,
        accentColor: const Color(0xff15803d),
      ),
    ];

    return NeighborProgress(
      level: tier.level,
      levelTitle: tier.levelTitle,
      xp: totalXp,
      nextLevelXp: tier.nextLevelXp,
      levelFloorXp: tier.floorXp,
      discountPercent: tier.discountPercent,
      trustPoints: resolvedTrustPoints,
      quests: quests,
      badges: badges,
    );
  }
}

/// Interactive all-ages gamification card showing resident level, XP progress,
/// starter onboarding quests, and unlockable achievement badges.
class PadaroNeighborJourneyCard extends StatelessWidget {
  const PadaroNeighborJourneyCard({super.key, required this.progress});

  final NeighborProgress progress;

  void _showBadgeDetail(BuildContext context, NeighborBadge badge) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? colors.primary : badge.accentColor;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: badge.unlocked
                    ? accent.withValues(alpha: isDark ? 0.25 : 0.16)
                    : colors.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(
                badge.icon,
                size: 20,
                color: badge.unlocked ? accent : colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: PadaroSpace.md),
            Expanded(child: Text(badge.title)),
          ],
        ),
        content: Text(
          badge.unlocked
              ? 'Unlocked! ${badge.description}'
              : 'Locked — ${badge.description}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(PadaroSpace.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.85),
        ),
        boxShadow: PadaroShadows.card(colors),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PadaroSpace.md,
                    vertical: PadaroSpace.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(PadaroRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.military_tech_rounded,
                        size: 15,
                        color: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: PadaroSpace.xs),
                      Flexible(
                        child: Text(
                          'Level ${progress.level} · ${progress.levelTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: PadaroSpace.sm),
              Text(
                '${progress.xp} / ${progress.nextLevelXp} XP',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: PadaroSpace.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(PadaroRadius.pill),
            child: Semantics(
              label:
                  '${progress.xpToNextLevel} XP to Level ${progress.level + 1}',
              child: LinearProgressIndicator(
                value: progress.progress,
                minHeight: 8,
                backgroundColor: colors.surfaceContainerHigh,
                valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
              ),
            ),
          ),
          const SizedBox(height: PadaroSpace.sm),
          Wrap(
            spacing: PadaroSpace.sm,
            runSpacing: PadaroSpace.xs,
            children: [
              Text(
                '${progress.discountPercent}% deposit & rental discount',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '·',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              Text(
                '${progress.trustPoints} Trust Points',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: PadaroSpace.sm),
          Text(
            progress.completedQuests == progress.quests.length
                ? 'All starter rental milestones complete — Trusted Earner unlocked!'
                : 'Complete starter milestones (${progress.completedQuests}/${progress.quests.length}) to earn Trusted Earner.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: PadaroSpace.md),
          for (final quest in progress.quests) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: PadaroSpace.sm),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: quest.completed
                          ? status.background[PadaroTone.success]
                          : colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(PadaroRadius.sm),
                      border: Border.all(
                        color: quest.completed
                            ? status.foreground[PadaroTone.success]!.withValues(
                                alpha: 0.3,
                              )
                            : colors.outlineVariant,
                      ),
                    ),
                    child: Icon(
                      quest.completed ? Icons.check_rounded : quest.icon,
                      size: 14,
                      color: quest.completed
                          ? status.foreground[PadaroTone.success]
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: PadaroSpace.md),
                  Expanded(
                    child: Text(
                      quest.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: quest.completed
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: quest.completed
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    '+${quest.xp} XP',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: quest.completed
                          ? status.foreground[PadaroTone.success]
                          : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Divider(height: PadaroSpace.lg),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Achievement badges',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: PadaroSpace.sm),
              Text(
                '${progress.unlockedBadges}/${progress.badges.length} earned',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: PadaroSpace.md),
          SizedBox(
            height: math.max(
              92,
              58 + MediaQuery.textScalerOf(context).scale(36),
            ),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: progress.badges.length,
              separatorBuilder: (_, _) => const SizedBox(width: PadaroSpace.sm),
              itemBuilder: (context, index) {
                final badge = progress.badges[index];
                final tint = badge.unlocked
                    ? (isDark
                          ? badge.accentColor.withValues(alpha: 0.25)
                          : badge.accentColor.withValues(alpha: 0.13))
                    : colors.surfaceContainerLow;
                final iconColor = badge.unlocked
                    ? (isDark ? colors.primary : badge.accentColor)
                    : colors.onSurfaceVariant.withValues(alpha: 0.45);

                return Semantics(
                  button: true,
                  label:
                      '${badge.title} badge, ${badge.unlocked ? 'earned' : 'locked'}',
                  child: InkWell(
                    onTap: () => _showBadgeDetail(context, badge),
                    borderRadius: BorderRadius.circular(PadaroRadius.md),
                    child: SizedBox(
                      width: 78,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          const SizedBox(height: PadaroSpace.xs),
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: tint,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: badge.unlocked
                                    ? iconColor.withValues(alpha: 0.4)
                                    : colors.outlineVariant,
                                width: badge.unlocked ? 1.5 : 1,
                              ),
                            ),
                            child: Icon(badge.icon, size: 22, color: iconColor),
                          ),
                          const SizedBox(height: PadaroSpace.sm),
                          Text(
                            badge.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              height: 1.2,
                              color: badge.unlocked
                                  ? colors.onSurface
                                  : colors.onSurfaceVariant,
                              fontWeight: badge.unlocked
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
