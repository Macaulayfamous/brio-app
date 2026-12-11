import '../../../core/ui/brio_ui.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/ui/brio_art.dart';
import '../../../core/theme/app_colors.dart';
import '../models/brio_payment.dart';
import '../services/payment_service.dart';

class PaymentStatusScreen extends StatefulWidget {
  const PaymentStatusScreen({required this.initialPayment, super.key});

  final BrioPayment initialPayment;

  @override
  State<PaymentStatusScreen> createState() => _PaymentStatusScreenState();
}

class _PaymentStatusScreenState extends State<PaymentStatusScreen>
    with WidgetsBindingObserver {
  late final PaymentService _service;
  late BrioPayment _payment;
  Timer? _pollTimer;
  bool _loading = false;
  bool _openingCheckout = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _service = PaymentService();
    _payment = widget.initialPayment;
    WidgetsBinding.instance.addPostFrameCallback((_) => _openCheckout());
    _startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _service.dispose();
    super.dispose();
  }

  void _startPolling() {
    if (!_payment.isPending) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) => _refresh());
  }

  Future<void> _openCheckout() async {
    final url = _payment.checkoutUrl;
    if (url == null || url.isEmpty || _openingCheckout) return;
    setState(() => _openingCheckout = true);
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted) return;
    setState(() => _openingCheckout = false);
    if (!opened) {
      _message(
        tr(
          'Stripe Checkout could not be opened.',
          'No se pudo abrir el pago seguro de Stripe.',
        ),
      );
    }
  }

  Future<void> _refresh() async {
    if (_loading || !_payment.isPending) return;
    setState(() => _loading = true);
    try {
      final payment = await _service.getPayment(_payment.paymentId);
      if (!mounted) return;
      setState(() {
        _payment = payment;
        _loading = false;
      });
      if (!payment.isPending) _pollTimer?.cancel();
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message(_error(error));
    }
  }

  Future<void> _cancel() async {
    setState(() => _loading = true);
    try {
      final payment = await _service.cancelPayment(_payment.paymentId);
      if (!mounted) return;
      setState(() {
        _payment = payment;
        _loading = false;
      });
      _pollTimer?.cancel();
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message(_error(error));
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  String _error(Object error) =>
      error.toString().replaceFirst('ApiException: ', '');

  Color get _statusColor {
    if (_payment.isPaid) return AppColors.success;
    if (_payment.isPending) return AppColors.goldDark;
    if (_payment.isRefunded) return AppColors.blue;
    return AppColors.error;
  }

  IconData get _statusIcon {
    if (_payment.isPaid) return Icons.verified_rounded;
    if (_payment.isPending) return Icons.hourglass_top_rounded;
    if (_payment.isRefunded) return Icons.currency_exchange_rounded;
    return Icons.error_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: BrioText(tr('Registration payment', 'Pago de inscripción')),
        actions: [
          IconButton(
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: brioHeroGradient,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: AppColors.goldSoft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(_statusIcon, color: _statusColor, size: 31),
                  ),
                  const SizedBox(height: 17),
                  BrioText(
                    _payment.statusLabel,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  BrioText(
                    _payment.isPending
                        ? tr(
                            'Complete the secure Stripe checkout, then return to Brio.',
                            'Completa el pago seguro con Stripe y luego regresa a Brio.',
                          )
                        : _payment.isPaid
                        ? tr(
                            'Your payment was verified and your registration was submitted.',
                            'Tu pago fue verificado y tu inscripción fue enviada.',
                          )
                        : tr(
                            'This checkout is no longer active.',
                            'Este proceso de pago ya no está activo.',
                          ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _PaymentDetails(payment: _payment),
            if (_loading) ...[
              const SizedBox(height: 18),
              const LinearProgressIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.goldSoft,
              ),
            ],
            const SizedBox(height: 24),
            if (_payment.isPending) ...[
              FilledButton.icon(
                onPressed: _openingCheckout ? null : _openCheckout,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: AppColors.goldDark,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.lock_rounded),
                label: BrioOneLine(
                  _openingCheckout
                      ? tr('Opening Stripe...', 'Abriendo Stripe...')
                      : tr(
                          'Continue secure payment',
                          'Continuar al pago seguro',
                        ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _loading ? null : _cancel,
                child: BrioText(tr('Cancel checkout', 'Cancelar pago')),
              ),
            ] else
              FilledButton(
                onPressed: () => Navigator.of(context).pop(_payment),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: BrioText(tr('Return to event', 'Volver al evento')),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentDetails extends StatelessWidget {
  const _PaymentDetails({required this.payment});
  final BrioPayment payment;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarm,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.goldBorder),
      ),
      child: Column(
        children: [
          _row(tr('Event', 'Evento'), payment.eventName),
          _row(tr('Amount', 'Importe'), payment.formattedAmount),
          _row(
            tr('Payment reference', 'Referencia de pago'),
            payment.paymentId,
            divider: false,
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool divider = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: BoxDecoration(
        border: divider
            ? const Border(bottom: BorderSide(color: AppColors.goldBorder))
            : null,
      ),
      child: Row(
        children: [
          Flexible(
            child: BrioText(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: BrioText(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
