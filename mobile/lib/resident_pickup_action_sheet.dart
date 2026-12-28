import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'padaro_formatters.dart';
import 'resident_booking_chat.dart';
import 'resident_handover_pass.dart';
import 'resident_listing_schedule.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';

/// Opens a popup dialog for a booking whose pickup date has arrived, letting
/// the owner release the item or either party message / open the handover pass.
///
/// Returns `true` when an action modified the booking state.
Future<bool?> showPickupActionPopup(
  BuildContext context, {
  required SupabaseClient client,
  required int requestId,
  bool? isOwnerHint,
  String? fallbackItemName,
  String? fallbackCounterpartName,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => PickupActionDialog(
      client: client,
      requestId: requestId,
      isOwnerHint: isOwnerHint,
      fallbackItemName: fallbackItemName,
      fallbackCounterpartName: fallbackCounterpartName,
    ),
  );
}

/// Dialog showing live pickup status and role-specific quick actions.
class PickupActionDialog extends StatefulWidget {
  const PickupActionDialog({
    super.key,
    required this.client,
    required this.requestId,
    this.isOwnerHint,
    this.fallbackItemName,
    this.fallbackCounterpartName,
  });

  final SupabaseClient client;
  final int requestId;
  final bool? isOwnerHint;
  final String? fallbackItemName;
  final String? fallbackCounterpartName;

  @override
  State<PickupActionDialog> createState() => _PickupActionDialogState();
}

class _PickupActionDialogState extends State<PickupActionDialog> {
  late Future<HandoverPassData> _loadFuture = _load();
  bool _releasing = false;
  String? _actionError;

  Future<HandoverPassData> _load() async {
    final row = await widget.client
        .from('equipment_requests')
        .select('requester_id, $kHandoverRequestSelect')
        .eq('request_id', widget.requestId)
        .single();

    bool isOwner;
    if (widget.isOwnerHint != null) {
      isOwner = widget.isOwnerHint!;
    } else {
      final authId = widget.client.auth.currentUser?.id;
      int? residentId;
      if (authId != null) {
        try {
          final profile = await widget.client
              .from('user_accounts')
              .select('user_id')
              .eq('auth_user_id', authId)
              .maybeSingle();
          residentId = (profile?['user_id'] as num?)?.toInt();
        } catch (_) {
          residentId = null;
        }
      }
      final requesterId = (row['requester_id'] as num?)?.toInt();
      isOwner = residentId != null && requesterId != null
          ? requesterId != residentId
          : false;
    }

    String? counterpartName = widget.fallbackCounterpartName?.trim();
    try {
      final names = await widget.client.rpc<PostgrestList>(
        'booking_counterpart_names',
        params: {
          'target_request_ids': [widget.requestId],
        },
      );
      if (names.isNotEmpty) {
        final raw = (names.first['counterpart_name'] as String?)?.trim();
        if (raw != null && raw.isNotEmpty) {
          counterpartName = raw;
        }
      }
    } catch (_) {
      // Best-effort counterpart lookup.
    }

    final enriched = <String, dynamic>{
      ...row,
      if (counterpartName != null && counterpartName.isNotEmpty)
        'counterpart_name': counterpartName,
    };
    return HandoverPassData.fromRow(enriched, isOwner: isOwner);
  }

  Future<void> _releaseItem(HandoverPassData data) async {
    if (_releasing) return;
    setState(() {
      _releasing = true;
      _actionError = null;
    });
    try {
      await widget.client.rpc(
        'advance_equipment_request',
        params: {'target_request_id': data.requestId, 'action': 'release'},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Item marked released.')));
      Navigator.of(context).pop(true);
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _releasing = false;
        _actionError = error.message.isNotEmpty
            ? error.message
            : 'Could not release this item right now. Try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _releasing = false;
        _actionError =
            'Could not release this item. Check your connection and try again.';
      });
    }
  }

  Future<void> _openChat(HandoverPassData data) async {
    final navigator = Navigator.of(context);
    navigator.pop(false);
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => BookingChatScreen(
          client: widget.client,
          requestId: data.requestId,
          itemTitle: data.displayTitle,
          listingId: data.listingId,
          bookingStatus: data.statusLabel,
          counterpartName: data.counterpartName,
          pickupLocation: data.pickupLocation,
        ),
      ),
    );
  }

  Future<void> _openHandoverPass(HandoverPassData data) async {
    final navigator = Navigator.of(context);
    final changed = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => ResidentHandoverPassScreen(
          client: widget.client,
          initialData: data,
        ),
      ),
    );
    if (!mounted) return;
    if (changed == true) {
      navigator.pop(true);
    } else {
      setState(() {
        _loadFuture = _load();
      });
    }
  }

  String _formatDateLabel(HandoverPassData data) {
    final start = DateTime.tryParse(data.startDate);
    final end = DateTime.tryParse(data.endDate);
    if (start == null || end == null) {
      return '${data.startDate} – ${data.endDate}';
    }
    return formatShortDateRange(start, end);
  }

  String _statusHeadline(HandoverPassData data) {
    if (data.isOwner && data.isReadyToRelease) {
      return 'Ready to release for pickup';
    }
    if (data.isOwner && data.isAwaitingDeposit) {
      return 'Pickup due · Waiting for deposit';
    }
    if (!data.isOwner && data.isReadyToRelease) {
      return 'Ready for pickup today';
    }
    if (!data.isOwner && data.isAwaitingDeposit) {
      return 'Deposit needed for pickup';
    }
    return data.activeStepHeading;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PadaroRadius.xl),
      ),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: PadaroSpace.lg,
        vertical: PadaroSpace.xl,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(PadaroSpace.lg),
          child: FutureBuilder<HandoverPassData>(
            future: _loadFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.fallbackItemName ?? 'Pickup update',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          tooltip: 'Close',
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: PadaroSpace.xl),
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Loading pickup details',
                      ),
                    ),
                  ],
                );
              }

              if (snapshot.hasError || !snapshot.hasData) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.fallbackItemName ?? 'Pickup update',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          tooltip: 'Close',
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: PadaroSpace.sm),
                    Text(
                      'Could not load the latest pickup status. Check your connection and try again.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: PadaroSpace.lg),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Close'),
                        ),
                        const SizedBox(width: PadaroSpace.sm),
                        FilledButton(
                          onPressed: () => setState(() {
                            _loadFuture = _load();
                          }),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ],
                );
              }

              final data = snapshot.data!;
              final isPendingPickup =
                  data.transactionStatus == 'awaiting_release' &&
                  data.requestStatus == 'approved';

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        PadaroStatusChip(
                          label: data.statusLabel,
                          tone: data.statusTone,
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: _releasing
                              ? null
                              : () => Navigator.of(context).pop(false),
                          tooltip: 'Close',
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: PadaroSpace.xs),
                    Text(
                      _statusHeadline(data),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: PadaroSpace.xs),
                    Text(
                      data.displayTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: PadaroSpace.md),
                    Container(
                      padding: const EdgeInsets.all(PadaroSpace.md),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(PadaroRadius.md),
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DetailRow(
                            icon: Icons.calendar_today_outlined,
                            text: _formatDateLabel(data),
                          ),
                          if (data.counterpartLabel
                              case final counterpart?) ...[
                            const SizedBox(height: PadaroSpace.xs),
                            _DetailRow(
                              icon: Icons.person_outline_rounded,
                              text: counterpart,
                            ),
                          ],
                          if (data.pickupLocation case final location?) ...[
                            const SizedBox(height: PadaroSpace.xs),
                            _DetailRow(
                              icon: Icons.location_on_outlined,
                              text: location,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: PadaroSpace.md),
                    Text(
                      data.activeStepBody,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (_actionError case final error?) ...[
                      const SizedBox(height: PadaroSpace.md),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: PadaroSpace.lg),
                    if (isPendingPickup &&
                        data.isOwner &&
                        data.isReadyToRelease) ...[
                      SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: _releasing
                              ? null
                              : () => _releaseItem(data),
                          icon: _releasing
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.handshake_outlined, size: 18),
                          label: const Text('Release item now'),
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.sm),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: OutlinedButton.icon(
                          onPressed: _releasing ? null : () => _openChat(data),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Message renter'),
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.xs),
                      TextButton(
                        onPressed: _releasing
                            ? null
                            : () => _openHandoverPass(data),
                        child: const Text('View full pass'),
                      ),
                    ] else if (isPendingPickup &&
                        data.isOwner &&
                        data.isAwaitingDeposit) ...[
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: FilledButton.icon(
                          onPressed: () => _openChat(data),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Message renter'),
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.sm),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: OutlinedButton(
                          onPressed: () => _openHandoverPass(data),
                          child: const Text('View handover pass'),
                        ),
                      ),
                    ] else if (isPendingPickup &&
                        !data.isOwner &&
                        data.isReadyToRelease) ...[
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: FilledButton.icon(
                          onPressed: () => _openHandoverPass(data),
                          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                          label: const Text('Open pickup pass'),
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.sm),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: OutlinedButton.icon(
                          onPressed: () => _openChat(data),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Message owner'),
                        ),
                      ),
                    ] else if (isPendingPickup &&
                        !data.isOwner &&
                        data.isAwaitingDeposit) ...[
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: FilledButton.icon(
                          onPressed: () => _openHandoverPass(data),
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Pay deposit now'),
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.sm),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: OutlinedButton.icon(
                          onPressed: () => _openChat(data),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Message owner'),
                        ),
                      ),
                    ] else ...[
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: FilledButton(
                          onPressed: () => _openHandoverPass(data),
                          child: const Text('View booking'),
                        ),
                      ),
                    ],
                    const SizedBox(height: PadaroSpace.xs),
                    TextButton(
                      onPressed: _releasing
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Later'),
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: PadaroSpace.sm),
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}
