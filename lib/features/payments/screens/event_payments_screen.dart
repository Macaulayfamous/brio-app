import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/ui/brio_art.dart';
import '../../../core/theme/app_colors.dart';
import '../models/brio_payment.dart';
import '../services/payment_service.dart';
import 'my_payments_screen.dart';

class EventPaymentsScreen extends StatefulWidget {
  const EventPaymentsScreen({
    required this.eventId,
    required this.eventName,
    required this.currency,
    super.key,
  });

  final String eventId;
  final String eventName;
  final String currency;

  @override
  State<EventPaymentsScreen> createState() => _EventPaymentsScreenState();
}

class _EventPaymentsScreenState extends State<EventPaymentsScreen> {
  late final PaymentService _service;
  EventPaymentSummary? _summary;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = PaymentService();
    _load();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await _service.getEventPayments(widget.eventId);
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('ApiException: ', '');
        _loading = false;
      });
    }
  }

  String _money(int minor) {
    final amount = minor / 100;
    final value = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    return 'MXN $value';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: BrioText(tr('Event payments', 'Pagos del evento'))),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.goldDark),
              )
            : _error != null
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 100),
                  BrioText(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _load,
                    child: BrioText(tr('Try again', 'Reintentar')),
                  ),
                ],
              )
            : _content(),
      ),
    );
  }

  Widget _content() {
    final summary = _summary!;
    final paid = summary.totalsByStatusMinor['PAID'] ?? 0;
    final pending = summary.totalsByStatusMinor['PENDING'] ?? 0;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: brioHeroGradient,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                widget.eventName,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 17),
              Row(
                children: [
                  Expanded(
                    child: _total(
                      tr('Verified revenue', 'Ingresos verificados'),
                      _money(paid),
                      AppColors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _total(
                      tr('Pending checkout', 'Pagos pendientes'),
                      _money(pending),
                      AppColors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        BrioText(
          tr('Transactions', 'Transacciones'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (summary.payments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 60),
            child: BrioText(
              tr(
                'No payments for this event yet.',
                'Aún no hay pagos para este evento.',
              ),
              textAlign: TextAlign.center,
            ),
          )
        else
          ...summary.payments.map(
            (payment) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PaymentListCard(payment: payment),
            ),
          ),
      ],
    );
  }

  Widget _total(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          BrioText(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}
