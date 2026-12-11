import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../models/brio_payment.dart';
import '../services/payment_service.dart';
import 'payment_status_screen.dart';

class MyPaymentsScreen extends StatefulWidget {
  const MyPaymentsScreen({super.key});

  @override
  State<MyPaymentsScreen> createState() => _MyPaymentsScreenState();
}

class _MyPaymentsScreenState extends State<MyPaymentsScreen> {
  late final PaymentService _service;
  List<BrioPayment> _payments = const [];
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
      final payments = await _service.getMyPayments();
      if (!mounted) return;
      setState(() {
        _payments = payments;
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

  Future<void> _open(BrioPayment payment) async {
    await Navigator.of(context).push<BrioPayment>(
      MaterialPageRoute(
        builder: (_) => PaymentStatusScreen(initialPayment: payment),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: BrioText(tr('My payments', 'Mis pagos'))),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: _body(),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.goldDark),
      );
    }
    if (_error != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 100),
          const Icon(
            Icons.cloud_off_rounded,
            size: 44,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 14),
          BrioText(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _load,
            child: BrioText(tr('Try again', 'Reintentar')),
          ),
        ],
      );
    }
    if (_payments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 110),
          const Icon(
            Icons.receipt_long_outlined,
            size: 48,
            color: AppColors.goldDark,
          ),
          const SizedBox(height: 14),
          BrioText(
            tr('No event payments yet', 'Aún no tienes pagos de eventos'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          BrioText(
            tr(
              'Paid event registrations will appear here.',
              'Tus inscripciones pagadas aparecerán aquí.',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
      itemCount: _payments.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, index) => PaymentListCard(
        payment: _payments[index],
        onTap: () => _open(_payments[index]),
      ),
    );
  }
}

class PaymentListCard extends StatelessWidget {
  const PaymentListCard({required this.payment, this.onTap, super.key});

  final BrioPayment payment;
  final VoidCallback? onTap;

  Color get _color {
    if (payment.isPaid) return AppColors.success;
    if (payment.isPending) return AppColors.goldDark;
    if (payment.isRefunded) return AppColors.blue;
    return AppColors.error;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: payment.isPending
                  ? AppColors.goldBorder
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: payment.isPending
                      ? AppColors.goldSoft
                      : _color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: _color,
                  size: 22,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      payment.eventName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    BrioText(
                      payment.statusLabel,
                      style: TextStyle(
                        color: _color,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: BrioText(
                  payment.formattedAmount,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 7),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
