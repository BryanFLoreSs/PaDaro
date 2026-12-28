import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'padaro_formatters.dart';
import 'resident_theme.dart';

/// Minimum and maximum amounts a resident can top up in one checkout.
const num kMinTopUpPhp = 100;
const num kMaxTopUpPhp = 50000;
const List<num> kTopUpPresets = [100, 500, 1000, 2000];

/// One PayMongo GCash wallet top-up request of the signed-in resident.
@immutable
class WalletTopUp {
  const WalletTopUp({
    required this.topupId,
    required this.amountPhp,
    required this.status,
    this.checkoutUrl,
    this.paidAt,
    this.createdAt,
  });

  factory WalletTopUp.fromRow(Map<String, dynamic> row) {
    return WalletTopUp(
      topupId: (row['topup_id'] as num?)?.toInt() ?? 0,
      amountPhp: (row['amount_php'] as num?) ?? 0,
      status: (row['status'] as String?) ?? 'pending',
      checkoutUrl: row['paymongo_checkout_url'] as String?,
      paidAt: row['paid_at'] as String?,
      createdAt: row['created_at'] as String?,
    );
  }

  final int topupId;
  final num amountPhp;
  final String status;
  final String? checkoutUrl;
  final String? paidAt;
  final String? createdAt;

  String get statusLabel => switch (status) {
    'paid' => 'Credited',
    'pending' => 'Awaiting payment',
    'expired' => 'Expired',
    'cancelled' => 'Cancelled',
    _ => status,
  };
}

@immutable
class WalletTopUpCheckoutSession {
  const WalletTopUpCheckoutSession({
    required this.topupId,
    required this.checkoutId,
    required this.checkoutUrl,
    required this.amountPhp,
  });

  final int topupId;
  final String checkoutId;
  final String checkoutUrl;
  final num amountPhp;
}

Future<List<WalletTopUp>> fetchMyWalletTopUps(
  SupabaseClient client, {
  int limit = 5,
}) async {
  try {
    final rows = await client.rpc<PostgrestList>(
      'get_my_wallet_topups',
      params: {'p_limit': limit},
    );
    return [
      for (final row in rows) WalletTopUp.fromRow(Map<String, dynamic>.of(row)),
    ];
  } catch (_) {
    return const [];
  }
}

Future<WalletTopUpCheckoutSession> createWalletTopUpCheckout(
  SupabaseClient client, {
  required num amountPhp,
}) async {
  final response = await client.functions.invoke(
    'create-wallet-topup-checkout',
    body: {'amount_php': amountPhp},
  );
  final payload = response.data;
  if (payload is! Map) {
    throw Exception(
      'Could not start PayMongo GCash checkout. Please try again.',
    );
  }
  final checkoutUrl = payload['checkout_url'] as String?;
  final checkoutId = payload['checkout_id'] as String?;
  final topupId = (payload['topup_id'] as num?)?.toInt() ?? 0;
  final returnedAmount = (payload['amount_php'] as num?) ?? amountPhp;
  if (checkoutUrl == null || checkoutUrl.isEmpty || checkoutId == null) {
    throw Exception(
      'Could not start PayMongo GCash checkout. Please try again.',
    );
  }
  return WalletTopUpCheckoutSession(
    topupId: topupId,
    checkoutId: checkoutId,
    checkoutUrl: checkoutUrl,
    amountPhp: returnedAmount,
  );
}

String _friendlyTopUpError(Object error) {
  if (error is FunctionException) {
    final detail = error.details is Map
        ? error.details['error']?.toString()
        : null;
    if (detail != null && detail.isNotEmpty) {
      return detail;
    }
    return 'Could not start PayMongo GCash checkout. Please try again.';
  }
  if (error is PostgrestException && error.message.isNotEmpty) {
    return error.message;
  }
  return 'Could not start PayMongo GCash checkout. Check your connection and try again.';
}

/// Opens the On-App Balance top-up sheet. Resolves to `true` when the resident
/// launches a PayMongo checkout and wants the wallet balance refreshed.
Future<bool> showWalletTopUpSheet(
  BuildContext context,
  SupabaseClient client, {
  required num balancePhp,
  Future<WalletTopUpCheckoutSession> Function(num amountPhp)? createCheckout,
  Future<bool> Function(Uri url)? launchCheckout,
  Future<List<WalletTopUp>> Function()? loadHistory,
}) async {
  var launchedCheckout = false;
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _WalletTopUpSheet(
      balancePhp: balancePhp,
      createCheckout:
          createCheckout ??
          (amount) => createWalletTopUpCheckout(client, amountPhp: amount),
      launchCheckout:
          launchCheckout ??
          (url) => launchUrl(url, mode: LaunchMode.externalApplication),
      loadHistory: loadHistory ?? () => fetchMyWalletTopUps(client),
      onCheckoutLaunched: () => launchedCheckout = true,
    ),
  );
  return (result ?? false) || launchedCheckout;
}

class _WalletTopUpSheet extends StatefulWidget {
  const _WalletTopUpSheet({
    required this.balancePhp,
    required this.createCheckout,
    required this.launchCheckout,
    required this.loadHistory,
    this.onCheckoutLaunched,
  });

  final num balancePhp;
  final Future<WalletTopUpCheckoutSession> Function(num amountPhp)
  createCheckout;
  final Future<bool> Function(Uri url) launchCheckout;
  final Future<List<WalletTopUp>> Function() loadHistory;
  final VoidCallback? onCheckoutLaunched;

  @override
  State<_WalletTopUpSheet> createState() => _WalletTopUpSheetState();
}

class _WalletTopUpSheetState extends State<_WalletTopUpSheet>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController(text: '500');

  List<WalletTopUp> _history = const [];
  bool _loadingHistory = true;
  bool _submitting = false;
  bool _checkoutLaunched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadHistory();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _checkoutLaunched) {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    try {
      final list = await widget.loadHistory();
      if (!mounted) return;
      setState(() {
        _history = list;
        _loadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingHistory = false);
    }
  }

  num? _parseAmount(String? raw) {
    final cleaned = (raw ?? '').trim().replaceAll(',', '');
    return num.tryParse(cleaned);
  }

  void _selectPreset(num amount) {
    setState(() {
      _amountCtrl.text = amount.toStringAsFixed(0);
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = _parseAmount(_amountCtrl.text)!;
    setState(() => _submitting = true);
    try {
      final session = await widget.createCheckout(amount);
      if (!mounted) return;
      final opened = await widget.launchCheckout(
        Uri.parse(session.checkoutUrl),
      );
      if (!mounted) return;
      if (!opened) {
        setState(() {
          _error = 'Could not open PayMongo GCash checkout in your browser. Please check that a browser is installed and try again.';
        });
        return;
      }
      widget.onCheckoutLaunched?.call();
      setState(() => _checkoutLaunched = true);
      await _loadHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyTopUpError(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final selectedAmount = _parseAmount(_amountCtrl.text);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          PadaroSpace.lg,
          0,
          PadaroSpace.lg,
          PadaroSpace.lg + bottomInset,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Top up On-App Balance',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PadaroSpace.md,
                        vertical: PadaroSpace.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest.withValues(
                          alpha: 0.65,
                        ),
                        borderRadius: BorderRadius.circular(PadaroRadius.pill),
                      ),
                      child: Text(
                        'Balance ${formatPeso(widget.balancePhp)}',
                        style: PadaroTextStyles.numeric(
                          theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PadaroSpace.sm),
                Text(
                  'Add funds via PayMongo GCash. Your On-App Balance credits automatically once payment is confirmed.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: PadaroSpace.md),
                Wrap(
                  spacing: PadaroSpace.sm,
                  runSpacing: PadaroSpace.sm,
                  children: [
                    for (final preset in kTopUpPresets)
                      ChoiceChip(
                        label: Text(
                          formatPeso(preset),
                          style: PadaroTextStyles.numeric(
                            theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        selected: selectedAmount == preset,
                        onSelected: _submitting
                            ? null
                            : (_) => _selectPreset(preset),
                      ),
                  ],
                ),
                const SizedBox(height: PadaroSpace.md),
                TextFormField(
                  controller: _amountCtrl,
                  enabled: !_submitting,
                  style: PadaroTextStyles.numeric(theme.textTheme.bodyLarge),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Top-up amount (₱)',
                    prefixText: '₱ ',
                    helperText: 'Minimum ₱100 · Maximum ₱50,000',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) {
                    final parsed = _parseAmount(value);
                    if (parsed == null) {
                      return 'Enter a valid peso amount.';
                    }
                    if (parsed < kMinTopUpPhp) {
                      return 'Minimum top-up is ${formatPeso(kMinTopUpPhp)}.';
                    }
                    if (parsed > kMaxTopUpPhp) {
                      return 'Maximum top-up is ${formatPeso(kMaxTopUpPhp)}.';
                    }
                    return null;
                  },
                ),
                if (_checkoutLaunched) ...[
                  const SizedBox(height: PadaroSpace.md),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(PadaroSpace.md),
                      decoration: BoxDecoration(
                        color: status.background[PadaroTone.info],
                        borderRadius: BorderRadius.circular(PadaroRadius.md),
                        border: Border.all(
                          color: status.foreground[PadaroTone.info]!.withValues(
                            alpha: 0.22,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 18,
                                color: status.foreground[PadaroTone.info],
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              Expanded(
                                child: Text(
                                  'Complete payment in GCash, then tap Refresh balance below.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: status.foreground[PadaroTone.info],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: PadaroSpace.sm),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.pop(context, true),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Done · Refresh balance'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: PadaroSpace.sm),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(PadaroSpace.md),
                      decoration: BoxDecoration(
                        color: status.background[PadaroTone.danger],
                        borderRadius: BorderRadius.circular(PadaroRadius.md),
                        border: Border.all(
                          color: status.foreground[PadaroTone.danger]!
                              .withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: status.foreground[PadaroTone.danger],
                          ),
                          const SizedBox(width: PadaroSpace.sm),
                          Expanded(
                            child: Text(
                              _error!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: status.foreground[PadaroTone.danger],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: PadaroSpace.md),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(
                    _submitting ? 'Opening GCash…' : 'Top up with GCash',
                  ),
                ),
                if (!_loadingHistory && _history.isNotEmpty) ...[
                  const SizedBox(height: PadaroSpace.lg),
                  Text(
                    'Recent top-ups',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: PadaroSpace.xs),
                  for (final item in _history.take(3))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: PadaroSpace.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              formatPeso(item.amountPhp),
                              style: PadaroTextStyles.numeric(
                                theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            item.statusLabel,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: item.status == 'paid'
                                  ? status.foreground[PadaroTone.success]
                                  : colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
