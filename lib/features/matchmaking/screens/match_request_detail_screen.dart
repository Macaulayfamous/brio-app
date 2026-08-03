import 'package:flutter/material.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';

class MatchRequestDetailData {
  const MatchRequestDetailData({
    required this.matchRequestId,
    required this.status,
    required this.direction,
    required this.challenger,
    required this.defender,
    required this.message,
    required this.createdAt,
    this.respondedAt = '',
  });

  final String matchRequestId;
  final String status;
  final String direction;

  final MatchRequestBoxerData challenger;
  final MatchRequestBoxerData defender;

  final String message;
  final String createdAt;
  final String respondedAt;

  bool get isReceived {
    return direction.toUpperCase() == 'RECEIVED';
  }

  bool get isPending {
    return status.toUpperCase() == 'PENDING';
  }

  MatchRequestBoxerData get currentUserSide {
    return isReceived ? defender : challenger;
  }

  MatchRequestBoxerData get otherBoxer {
    return isReceived ? challenger : defender;
  }
}

class MatchRequestBoxerData {
  const MatchRequestBoxerData({
    required this.userId,
    required this.fullName,
    required this.ringName,
    required this.age,
    required this.ageDivision,
    required this.weight,
    required this.weightClass,
    required this.boxingLevel,
    required this.gym,
    required this.city,
    required this.state,
    required this.country,
    required this.profilePhotoUrl,
    required this.fights,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.kos,
  });

  final String userId;
  final String fullName;
  final String ringName;

  final int age;
  final String ageDivision;

  final double weight;
  final String weightClass;
  final String boxingLevel;

  final String gym;
  final String city;
  final String state;
  final String country;

  final String profilePhotoUrl;

  final int fights;
  final int wins;
  final int losses;
  final int draws;
  final int kos;

  String get displayName {
    if (ringName.trim().isNotEmpty) {
      return ringName.trim();
    }

    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }

    return 'Boxer';
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.trim().isNotEmpty).join(', ');
  }

  String get record {
    return '$wins-$losses-$draws';
  }

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'BR';
    }

    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }

    return '${parts.first.substring(0, 1)}'
            '${parts.last.substring(0, 1)}'
        .toUpperCase();
  }
}

class MatchRequestDetailScreen extends StatefulWidget {
  const MatchRequestDetailScreen({
    super.key,
    required this.request,
  });

  final MatchRequestDetailData request;

  @override
  State<MatchRequestDetailScreen> createState() {
    return _MatchRequestDetailScreenState();
  }
}

class _MatchRequestDetailScreenState
    extends State<MatchRequestDetailScreen> {
  late final ApiClient _apiClient;

  late String _status;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();

    _apiClient = ApiClient();
    _status = widget.request.status.toUpperCase();
  }

  @override
  void dispose() {
    _apiClient.close();
    super.dispose();
  }

  Future<String> _requireIdToken() async {
    final token = await SessionService.getIdToken();

    if (token == null || token.trim().isEmpty) {
      throw const ApiException(
        message:
            'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    return token.trim();
  }

  Future<void> _respond({
    required bool accept,
  }) async {
    if (_isUpdating || _status != 'PENDING') {
      return;
    }

    setState(() {
      _isUpdating = true;
    });

    try {
      final token = await _requireIdToken();

      await _apiClient.put(
        ApiEndpoints.respondToMatchRequest,
        accessToken: token,
        body: <String, dynamic>{
          'matchRequestId':
              widget.request.matchRequestId,
          'action':
              accept ? 'ACCEPTED' : 'DECLINED',
        },
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _status =
            accept ? 'ACCEPTED' : 'DECLINED';
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              accept
                  ? 'Match request accepted.'
                  : 'Match request declined.',
            ),
          ),
        );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(error.message),
          ),
        );
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'The match request could not be updated.',
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '$feature will be added when its backend is ready.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final challenger =
        widget.request.challenger;

    final defender =
        widget.request.defender;

    final ageDifference =
        (challenger.age - defender.age).abs();

    final weightDifference =
        (challenger.weight - defender.weight).abs();

    final fightDifference =
        (challenger.fights - defender.fights).abs();

    final sameAgeDivision =
        challenger.ageDivision.trim().toLowerCase() ==
            defender.ageDivision.trim().toLowerCase();

    final canRespond =
        widget.request.isReceived &&
        _status == 'PENDING';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Match request',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(
              right: 16,
            ),
            child: _StatusBadge(
              status: _status,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  18,
                  18,
                  18,
                  28,
                ),
                children: [
                  _BoxerComparisonCard(
                    challenger: challenger,
                    defender: defender,
                  ),
                  const SizedBox(height: 14),
                  _ComparisonSummaryCard(
                    ageDifference: ageDifference,
                    weightDifference:
                        weightDifference,
                    fightDifference:
                        fightDifference,
                    sameAgeDivision:
                        sameAgeDivision,
                  ),
                  const SizedBox(height: 14),
                  if (widget
                      .request.message.isNotEmpty)
                    _InformationCard(
                      title: 'Request message',
                      child: Text(
                        widget.request.message,
                        style: const TextStyle(
                          color:
                              AppColors.textSecondary,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  if (widget
                      .request.message.isNotEmpty)
                    const SizedBox(height: 14),
                  _InformationCard(
                    title: 'Proposed event',
                    child: const _EmptyFeatureRow(
                      icon:
                          Icons.calendar_month_outlined,
                      title:
                          'No event proposed yet',
                      description:
                          'Event date, venue and rounds will appear here when event proposals are added.',
                    ),
                  ),
                  const SizedBox(height: 14),
                  _InformationCard(
                    title: 'Rules and safety',
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        _SafetyRow(
                          icon: sameAgeDivision
                              ? Icons
                                  .verified_user_outlined
                              : Icons
                                  .warning_amber_rounded,
                          title: sameAgeDivision
                              ? 'Same age division'
                              : 'Different age divisions',
                          description: sameAgeDivision
                              ? 'Both boxer profiles use the same age division.'
                              : 'A qualified coach or organiser should review eligibility before any bout.',
                        ),
                        const SizedBox(height: 14),
                        _SafetyRow(
                          icon:
                              Icons.scale_outlined,
                          title:
                              '${_formatNumber(weightDifference)} weight difference',
                          description:
                              'Weight and weight-class rules should be confirmed before sparring or competition.',
                        ),
                        const SizedBox(height: 14),
                        _SafetyRow(
                          icon: Icons
                              .sports_mma_outlined,
                          title:
                              '$fightDifference fight experience difference',
                          description:
                              'Coaches should confirm that both boxers have suitable experience.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _InformationCard(
                    title: 'Request information',
                    child: Column(
                      children: [
                        _DetailRow(
                          label: 'Created',
                          value: _formatDate(
                            widget
                                .request.createdAt,
                          ),
                        ),
                        const Divider(height: 24),
                        _DetailRow(
                          label: 'Request ID',
                          value: widget.request
                              .matchRequestId,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _BottomActions(
              canRespond: canRespond,
              isUpdating: _isUpdating,
              status: _status,
              onAccept: () {
                _respond(accept: true);
              },
              onDecline: () {
                _respond(accept: false);
              },
              onSuggestChanges: () {
                _showComingSoon(
                  'Suggest changes',
                );
              },
              onMessageTrainer: () {
                _showComingSoon(
                  'Trainer messaging',
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BoxerComparisonCard extends StatelessWidget {
  const _BoxerComparisonCard({
    required this.challenger,
    required this.defender,
  });

  final MatchRequestBoxerData challenger;
  final MatchRequestBoxerData defender;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        children: [
          _BoxerSide(
            boxer: challenger,
            label: 'Challenger',
            darkLabel: false,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(
              vertical: 16,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Divider(),
                ),
                Padding(
                  padding:
                      EdgeInsets.symmetric(
                    horizontal: 12,
                  ),
                  child: Text(
                    'VS',
                    style: TextStyle(
                      color:
                          AppColors.goldDark,
                      fontSize: 12,
                      fontWeight:
                          FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(),
                ),
              ],
            ),
          ),
          _BoxerSide(
            boxer: defender,
            label: 'Defender',
            darkLabel: true,
          ),
        ],
      ),
    );
  }
}

class _BoxerSide extends StatelessWidget {
  const _BoxerSide({
    required this.boxer,
    required this.label,
    required this.darkLabel,
  });

  final MatchRequestBoxerData boxer;
  final String label;
  final bool darkLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        _BoxerAvatar(
          boxer: boxer,
          size: 62,
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                boxer.displayName,
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (boxer.fullName.isNotEmpty &&
                  boxer.fullName !=
                      boxer.displayName) ...[
                const SizedBox(height: 3),
                Text(
                  boxer.fullName,
                  maxLines: 1,
                  overflow:
                      TextOverflow.ellipsis,
                  style: const TextStyle(
                    color:
                        AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                <String>[
                  boxer.gym,
                  boxer.boxingLevel,
                ].where(
                  (value) =>
                      value.isNotEmpty,
                ).join(' • '),
                style: const TextStyle(
                  color:
                      AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _CompactStat(
                    label: 'Age',
                    value: boxer.age > 0
                        ? '${boxer.age}'
                        : '—',
                  ),
                  _CompactStat(
                    label: 'Weight',
                    value: boxer.weight > 0
                        ? _formatNumber(
                            boxer.weight,
                          )
                        : '—',
                  ),
                  _CompactStat(
                    label: 'Record',
                    value: boxer.record,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding:
              const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: darkLabel
                ? AppColors.primary
                : AppColors.goldSoft,
            borderRadius:
                BorderRadius.circular(5),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: darkLabel
                  ? AppColors.white
                  : AppColors.goldDark,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactStat extends StatelessWidget {
  const _CompactStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 9.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow:
                TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonSummaryCard
    extends StatelessWidget {
  const _ComparisonSummaryCard({
    required this.ageDifference,
    required this.weightDifference,
    required this.fightDifference,
    required this.sameAgeDivision,
  });

  final int ageDifference;
  final double weightDifference;
  final int fightDifference;
  final bool sameAgeDivision;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: sameAgeDivision
            ? AppColors.surface
            : AppColors.goldSoft,
        borderRadius:
            BorderRadius.circular(14),
        border: Border.all(
          color: sameAgeDivision
              ? AppColors.border
              : AppColors.goldBorder,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.balance_outlined,
                color: AppColors.goldDark,
                size: 20,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Match comparison',
                  style: TextStyle(
                    color:
                        AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius:
                      BorderRadius.circular(
                    100,
                  ),
                  border: Border.all(
                    color:
                        AppColors.goldBorder,
                  ),
                ),
                child: Text(
                  '$ageDifference ${ageDifference == 1 ? 'year' : 'years'} age gap',
                  style: const TextStyle(
                    color:
                        AppColors.goldDark,
                    fontSize: 10,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _ComparisonTile(
                label: 'Weight gap',
                value:
                    _formatNumber(weightDifference),
              ),
              const SizedBox(width: 10),
              _ComparisonTile(
                label: 'Experience gap',
                value:
                    '$fightDifference ${fightDifference == 1 ? 'fight' : 'fights'}',
              ),
            ],
          ),
          if (!sameAgeDivision) ...[
            const SizedBox(height: 14),
            const Text(
              'Age divisions differ. This discovery result is not an eligibility approval.',
              style: TextStyle(
                color: AppColors.goldDark,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ComparisonTile extends StatelessWidget {
  const _ComparisonTile({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius:
              BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(
                color:
                    AppColors.textPrimary,
                fontSize: 12,
                fontWeight:
                    FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InformationCard extends StatelessWidget {
  const _InformationCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius:
            BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _EmptyFeatureRow extends StatelessWidget {
  const _EmptyFeatureRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.goldSoft,
            borderRadius:
                BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: AppColors.goldDark,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color:
                      AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(
                  color:
                      AppColors.textSecondary,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SafetyRow extends StatelessWidget {
  const _SafetyRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: AppColors.goldDark,
          size: 19,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color:
                      AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight:
                      FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  color:
                      AppColors.textSecondary,
                  fontSize: 10.8,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
        const Spacer(),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.canRespond,
    required this.isUpdating,
    required this.status,
    required this.onAccept,
    required this.onDecline,
    required this.onSuggestChanges,
    required this.onMessageTrainer,
  });

  final bool canRespond;
  final bool isUpdating;
  final String status;

  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onSuggestChanges;
  final VoidCallback onMessageTrainer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(
          top: BorderSide(
            color: AppColors.divider,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canRespond)
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: isUpdating
                          ? null
                          : onAccept,
                      icon: isUpdating
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2,
                                color:
                                    AppColors.gold,
                              ),
                            )
                          : const Icon(
                              Icons.check_rounded,
                              size: 18,
                            ),
                      label: const Text(
                        'Accept match',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: isUpdating
                          ? null
                          : onDecline,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                      ),
                      label: const Text(
                        'Decline',
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                vertical: 13,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: status == 'ACCEPTED'
                    ? AppColors.successSoft
                    : AppColors.surface,
                borderRadius:
                    BorderRadius.circular(9),
                border: Border.all(
                  color: status == 'ACCEPTED'
                      ? const Color(
                          0xFFB9DFC9,
                        )
                      : AppColors.border,
                ),
              ),
              child: Text(
                status == 'ACCEPTED'
                    ? 'Match accepted'
                    : status == 'DECLINED'
                        ? 'Match declined'
                        : 'Awaiting the receiver’s response',
                style: TextStyle(
                  color: status == 'ACCEPTED'
                      ? AppColors.success
                      : AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed:
                        onSuggestChanges,
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 17,
                    ),
                    label: const Text(
                      'Suggest changes',
                      style: TextStyle(
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed:
                        onMessageTrainer,
                    icon: const Icon(
                      Icons.chat_bubble_outline,
                      size: 17,
                    ),
                    label: const Text(
                      'Message trainer',
                      style: TextStyle(
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.status,
  });

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized =
        status.toUpperCase();

    final Color background;
    final Color foreground;
    final String label;

    if (normalized == 'ACCEPTED') {
      background =
          const Color(0xFFE1F3E8);
      foreground =
          const Color(0xFF276B45);
      label = 'Accepted';
    } else if (normalized == 'DECLINED') {
      background =
          const Color(0xFFF0F0F2);
      foreground =
          AppColors.textSecondary;
      label = 'Declined';
    } else {
      background = AppColors.goldSoft;
      foreground = AppColors.goldDark;
      label = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius:
            BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _BoxerAvatar extends StatelessWidget {
  const _BoxerAvatar({
    required this.boxer,
    required this.size,
  });

  final MatchRequestBoxerData boxer;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (boxer.profilePhotoUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          boxer.profilePhotoUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _InitialsAvatar(
              initials: boxer.initials,
              size: size,
            );
          },
        ),
      );
    }

    return _InitialsAvatar(
      initials: boxer.initials,
      size: size,
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({
    required this.initials,
    required this.size,
  });

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.goldSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.primary,
          fontSize: size * 0.27,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

String _formatNumber(double value) {
  if (value == value.roundToDouble()) {
    return '${value.toInt()} kg';
  }

  return '${value.toStringAsFixed(1)} kg';
}

String _formatDate(String value) {
  final date = DateTime.tryParse(value);

  if (date == null) {
    return value.isEmpty ? 'Not available' : value;
  }

  final local = date.toLocal();

  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final hour = local.hour == 0
      ? 12
      : local.hour > 12
          ? local.hour - 12
          : local.hour;

  final minute =
      local.minute.toString().padLeft(2, '0');

  final period =
      local.hour >= 12 ? 'PM' : 'AM';

  return '${months[local.month - 1]} '
      '${local.day}, ${local.year} • '
      '$hour:$minute $period';
}