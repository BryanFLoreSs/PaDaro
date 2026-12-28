import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'padaro_formatters.dart';
import 'resident_achievements.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';
import 'padaro_skeleton.dart';

/// Persisted wallet, Trust Points, and level tier summary for the signed-in resident.
@immutable
class ResidentWalletSummary {
  const ResidentWalletSummary({
    required this.userId,
    required this.xp,
    required this.trustPoints,
    required this.balancePhp,
    required this.level,
    required this.levelTitle,
    required this.discountPercent,
    required this.floorXp,
    required this.nextLevelXp,
    required this.canPublishPaidRentals,
  });

  factory ResidentWalletSummary.fromRow(Map<String, dynamic> row) {
    final xp = (row['xp'] as num?)?.toInt() ?? 0;
    final tier = NeighborProgress.tierForXp(xp);
    final level = (row['level'] as num?)?.toInt() ?? tier.level;
    return ResidentWalletSummary(
      userId: (row['user_id'] as num?)?.toInt() ?? 0,
      xp: xp,
      trustPoints: (row['trust_points'] as num?)?.toInt() ?? 0,
      balancePhp: (row['balance_php'] as num?) ?? 0,
      level: level,
      levelTitle: (row['level_title'] as String?) ?? tier.levelTitle,
      discountPercent:
          (row['discount_percent'] as num?)?.toInt() ?? tier.discountPercent,
      floorXp: (row['floor_xp'] as num?)?.toInt() ?? tier.floorXp,
      nextLevelXp: (row['next_level_xp'] as num?)?.toInt() ?? tier.nextLevelXp,
      canPublishPaidRentals: (row['can_publish_paid_rentals'] as bool?) ?? true,
    );
  }

  factory ResidentWalletSummary.fallbackFromProgress(
    NeighborProgress progress, {
    int userId = 0,
    num balancePhp = 0,
  }) {
    return ResidentWalletSummary(
      userId: userId,
      xp: progress.xp,
      trustPoints: progress.trustPoints,
      balancePhp: balancePhp,
      level: progress.level,
      levelTitle: progress.levelTitle,
      discountPercent: progress.discountPercent,
      floorXp: progress.levelFloorXp,
      nextLevelXp: progress.nextLevelXp,
      canPublishPaidRentals: progress.canPublishPaidRentals,
    );
  }

  final int userId;
  final int xp;
  final int trustPoints;
  final num balancePhp;
  final int level;
  final String levelTitle;
  final int discountPercent;
  final int floorXp;
  final int nextLevelXp;
  final bool canPublishPaidRentals;

  int get xpToNextLevel => (nextLevelXp - xp).clamp(0, nextLevelXp);
  String get formattedBalance => formatPeso(balancePhp);
}

/// Single entry from the resident's combined wallet & Trust Points ledger.
@immutable
class WalletActivityEntry {
  const WalletActivityEntry({
    required this.kind,
    required this.amountLabel,
    required this.description,
    this.createdAt,
    this.requestId,
  });

  factory WalletActivityEntry.fromRow(Map<String, dynamic> row) {
    return WalletActivityEntry(
      kind: (row['kind'] as String?) ?? 'wallet',
      amountLabel: (row['amount_label'] as String?) ?? '',
      description: (row['description'] as String?) ?? '',
      createdAt: row['created_at'] as String?,
      requestId: (row['request_id'] as num?)?.toInt(),
    );
  }

  final String kind;
  final String amountLabel;
  final String description;
  final String? createdAt;
  final int? requestId;
}

/// Fetches the signed-in resident's wallet summary. Returns `null` gracefully
/// when running against a test mock or environment without the RPC.
Future<ResidentWalletSummary?> fetchResidentWalletSummary(
  SupabaseClient client,
) async {
  try {
    final rows = await client.rpc<PostgrestList>('get_my_wallet_summary');
    if (rows.isEmpty) return null;
    return ResidentWalletSummary.fromRow(Map<String, dynamic>.of(rows.first));
  } catch (_) {
    return null;
  }
}

/// Fetches recent on-app balance and Trust Points ledger entries.
Future<List<WalletActivityEntry>> fetchResidentWalletActivity(
  SupabaseClient client, {
  int limit = 30,
}) async {
  try {
    final rows = await client.rpc<PostgrestList>(
      'get_my_wallet_activity',
      params: {'p_limit': limit},
    );
    return [
      for (final row in rows)
        WalletActivityEntry.fromRow(Map<String, dynamic>.of(row)),
    ];
  } catch (_) {
    return const [];
  }
}

/// Displays the resident's On-App Balance, spendable Trust Points, and tier discount.
class PadaroWalletCard extends StatelessWidget {
  const PadaroWalletCard({
    super.key,
    required this.summary,
    this.onViewHistory,
    this.onTopUp,
    this.onWithdraw,
  });

  final ResidentWalletSummary summary;
  final VoidCallback? onViewHistory;

  /// Opens the PayMongo GCash top-up flow. Hidden when `null`.
  final VoidCallback? onTopUp;

  /// Opens the cash-out flow. Hidden when `null`.
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.4;

    final balanceBox = Container(
      width: largeText ? double.infinity : null,
      padding: const EdgeInsets.all(PadaroSpace.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PadaroRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'On-App Balance',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: PadaroSpace.xs),
          Text(
            summary.formattedBalance,
            style: PadaroTextStyles.numeric(
              theme.textTheme.titleLarge?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );

    final pointsBox = Container(
      width: largeText ? double.infinity : null,
      padding: const EdgeInsets.all(PadaroSpace.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PadaroRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Trust Points',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: PadaroSpace.xs),
          Text(
            '${summary.trustPoints} pts',
            style: PadaroTextStyles.numeric(
              theme.textTheme.titleLarge?.copyWith(
                color: colors.secondary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );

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
          Wrap(
            spacing: PadaroSpace.sm,
            runSpacing: PadaroSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: PadaroSpace.sm),
                  Flexible(
                    child: Text(
                      'Balance & Trust Points',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: PadaroSpace.md,
                  vertical: PadaroSpace.xs,
                ),
                decoration: BoxDecoration(
                  color: status.background[PadaroTone.info],
                  borderRadius: BorderRadius.circular(PadaroRadius.pill),
                ),
                child: Text(
                  'Level ${summary.level} · ${summary.discountPercent}% off',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: status.foreground[PadaroTone.info],
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: PadaroSpace.md),
          if (largeText) ...[
            balanceBox,
            const SizedBox(height: PadaroSpace.sm),
            pointsBox,
          ] else
            Row(
              children: [
                Expanded(child: balanceBox),
                const SizedBox(width: PadaroSpace.sm),
                Expanded(child: pointsBox),
              ],
            ),
          const SizedBox(height: PadaroSpace.sm),
          Text(
            'Use Trust Points (1 pt = ₱1) as a non-refundable deposit. Tier discount (${summary.discountPercent}%) applies to deposits and rental fees.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (onViewHistory != null) ...[
            const SizedBox(height: PadaroSpace.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onViewHistory,
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text('View balance & points history'),
              ),
            ),
          ],
          if (onTopUp != null || onWithdraw != null) ...[
            const SizedBox(height: PadaroSpace.xs),
            LayoutBuilder(
              builder: (context, constraints) {
                final stackActions = largeText || constraints.maxWidth < 320;
                if (stackActions) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (onTopUp != null)
                        FilledButton.icon(
                          onPressed: onTopUp,
                          icon: const Icon(Icons.add_card_outlined, size: 18),
                          label: const Text('Top up'),
                        ),
                      if (onTopUp != null && onWithdraw != null)
                        const SizedBox(height: PadaroSpace.sm),
                      if (onWithdraw != null)
                        FilledButton.tonalIcon(
                          onPressed: onWithdraw,
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Withdraw'),
                        ),
                    ],
                  );
                }
                return Row(
                  children: [
                    if (onTopUp != null)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onTopUp,
                          icon: const Icon(Icons.add_card_outlined, size: 18),
                          label: const Text('Top up'),
                        ),
                      ),
                    if (onTopUp != null && onWithdraw != null)
                      const SizedBox(width: PadaroSpace.sm),
                    if (onWithdraw != null)
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: onWithdraw,
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Withdraw'),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens a bottom sheet showing the resident's recent balance and Trust Points ledger.
Future<void> showResidentWalletHistorySheet(
  BuildContext context,
  SupabaseClient client,
  ResidentWalletSummary summary,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) =>
        _ResidentWalletHistorySheet(client: client, summary: summary),
  );
}

class _ResidentWalletHistorySheet extends StatefulWidget {
  const _ResidentWalletHistorySheet({
    required this.client,
    required this.summary,
  });

  final SupabaseClient client;
  final ResidentWalletSummary summary;

  @override
  State<_ResidentWalletHistorySheet> createState() =>
      _ResidentWalletHistorySheetState();
}

class _ResidentWalletHistorySheetState
    extends State<_ResidentWalletHistorySheet> {
  late Future<List<WalletActivityEntry>> _activityFuture;

  @override
  void initState() {
    super.initState();
    _activityFuture = fetchResidentWalletActivity(widget.client);
  }

  void _retry() {
    setState(() {
      _activityFuture = fetchResidentWalletActivity(widget.client);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final summary = widget.summary;

    return SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(
            PadaroSpace.lg,
            0,
            PadaroSpace.lg,
            PadaroSpace.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Balance & Trust Points History',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: PadaroSpace.xs),
              Text(
                'Balance: ${summary.formattedBalance} · Trust Points: ${summary.trustPoints} pts · Level ${summary.level} (${summary.discountPercent}% off)',
                style: PadaroTextStyles.numeric(
                  theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: PadaroSpace.md),
              Expanded(
                child: FutureBuilder<List<WalletActivityEntry>>(
                  future: _activityFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const PadaroSkeletonList(
                        style: PadaroSkeletonStyle.row,
                        label: 'Loading history',
                        padding: EdgeInsets.zero,
                      );
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const PadaroErrorBanner(
                              message: 'Could not load activity. Check your connection and try again.',
                            ),
                            const SizedBox(height: PadaroSpace.md),
                            FilledButton.tonalIcon(
                              onPressed: _retry,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      );
                    }
                    final entries = snapshot.data ?? const [];
                    if (entries.isEmpty) {
                      return Center(
                        child: Text(
                          'No balance or Trust Points activity yet. Complete verifications, listings, or returns to earn rewards.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      controller: scrollController,
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final isPositive = !entry.amountLabel.startsWith('-');
                        final tone = isPositive
                            ? PadaroTone.success
                            : PadaroTone.attention;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            entry.kind == 'points'
                                ? Icons.stars_rounded
                                : Icons.account_balance_wallet_outlined,
                            color: status.foreground[tone],
                          ),
                          title: Text(entry.description),
                          trailing: Text(
                            entry.amountLabel,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: status.foreground[tone],
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        );
                      },
                    );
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
