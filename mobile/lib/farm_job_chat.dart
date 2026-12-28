import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'farm_jobs_models.dart';
import 'padaro_skeleton.dart';
import 'resident_app_bar.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';

/// Participant-only in-app chat for a single PaDaro farm job application.
class FarmJobChatScreen extends StatefulWidget {
  const FarmJobChatScreen({
    super.key,
    required this.client,
    required this.applicationId,
    required this.jobTitle,
    required this.counterpartName,
    this.applicationStatus,
    this.paySummary,
    this.locationText,
  });

  final SupabaseClient client;
  final int applicationId;
  final String jobTitle;
  final String counterpartName;
  final String? applicationStatus;
  final String? paySummary;
  final String? locationText;

  @override
  State<FarmJobChatScreen> createState() => _FarmJobChatScreenState();
}

class _FarmJobChatScreenState extends State<FarmJobChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _pollTimer;
  List<FarmJobMessage> _messages = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(scrollToEnd: true);
    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _load(quiet: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false, bool scrollToEnd = false}) async {
    if (!quiet && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final raw = await widget.client.rpc(
        'list_farm_job_messages',
        params: {'target_application_id': widget.applicationId},
      );
      if (!mounted) return;
      final list = (raw as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FarmJobMessage.fromMap)
          .toList();
      final hadMore = list.length > _messages.length;
      setState(() {
        _messages = list;
        _loading = false;
        _error = null;
      });
      if (scrollToEnd || hadMore) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom());
      }
    } catch (error) {
      if (!mounted) return;
      if (!quiet) {
        setState(() {
          _loading = false;
          _error = 'Could not load job messages. Check your connection and try again.';
        });
      }
    }
  }

  void _jumpToBottom() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: PadaroMotion.of(context, PadaroMotion.medium),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.client.rpc(
        'send_farm_job_message',
        params: {
          'target_application_id': widget.applicationId,
          'message_body': body,
        },
      );
      _input.clear();
      await _load(quiet: true, scrollToEnd: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not send message. Check your connection and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final min = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusLabel = switch (widget.applicationStatus) {
      'accepted' => 'Accepted',
      'declined' => 'Declined',
      'withdrawn' => 'Withdrawn',
      _ => 'Pending',
    };
    final statusTone = switch (widget.applicationStatus) {
      'accepted' => PadaroTone.success,
      'declined' => PadaroTone.danger,
      'withdrawn' => PadaroTone.neutral,
      _ => PadaroTone.attention,
    };

    return Scaffold(
      appBar: ResidentAppBar(
        title: widget.counterpartName,
        actions: [
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: () => _load(scrollToEnd: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: PadaroSpace.lg,
              vertical: PadaroSpace.md,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                bottom: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.85),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.jobTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.xs),
                      Text(
                        [
                          if (widget.paySummary != null) widget.paySummary!,
                          if (widget.locationText != null &&
                              widget.locationText!.isNotEmpty)
                            widget.locationText!,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: PadaroSpace.sm),
                PadaroStatusChip(label: statusLabel, tone: statusTone),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const PadaroSkeletonList(count: 3)
                : _error != null
                ? Center(
                    child: PadaroStateMessage(
                      icon: Icons.error_outline,
                      tone: PadaroTone.danger,
                      title: 'Messages unavailable',
                      message: _error!,
                      actionLabel: 'Try again',
                      onAction: () => _load(scrollToEnd: true),
                    ),
                  )
                : _messages.isEmpty
                ? const Center(
                    child: PadaroStateMessage(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Start the conversation',
                      message: 'Coordinate start time, tools to bring, and meeting spot here.',
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _load(scrollToEnd: true),
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(PadaroSpace.lg),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final msg = _messages[index];
                        final align = msg.isMine
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start;
                        final bubbleColor = msg.isMine
                            ? colors.primary
                            : colors.surface;
                        final textColor = msg.isMine
                            ? colors.onPrimary
                            : colors.onSurface;
                        final metaColor = msg.isMine
                            ? colors.onPrimary.withValues(alpha: 0.78)
                            : colors.onSurfaceVariant;

                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: PadaroSpace.sm,
                          ),
                          child: Column(
                            crossAxisAlignment: align,
                            children: [
                              Container(
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.sizeOf(context).width * 0.76,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: PadaroSpace.md,
                                  vertical: PadaroSpace.md,
                                ),
                                decoration: BoxDecoration(
                                  color: bubbleColor,
                                  borderRadius: BorderRadius.circular(
                                    PadaroRadius.lg,
                                  ),
                                  border: msg.isMine
                                      ? null
                                      : Border.all(
                                          color: colors.outlineVariant
                                              .withValues(alpha: 0.85),
                                        ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!msg.isMine) ...[
                                      Text(
                                        msg.senderName,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: colors.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: PadaroSpace.xs),
                                    ],
                                    Text(
                                      msg.body,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: textColor),
                                    ),
                                    const SizedBox(height: PadaroSpace.xs),
                                    Text(
                                      _formatTime(msg.createdAt),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: metaColor),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                PadaroSpace.md,
                PadaroSpace.sm,
                PadaroSpace.md,
                PadaroSpace.sm,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(
                    color: colors.outlineVariant.withValues(alpha: 0.85),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Write a message…',
                        counterText: '',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: PadaroSpace.sm),
                  Tooltip(
                    message: 'Send message',
                    child: Semantics(
                      button: true,
                      label: _sending ? 'Sending message' : 'Send message',
                      child: FilledButton(
                        onPressed: _sending ? null : _send,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: PadaroSpace.md,
                          ),
                        ),
                        child: _sending
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.onPrimary,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
