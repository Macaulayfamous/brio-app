import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/achievement.dart';
import '../../services/achievement_service.dart';
import '../organizer/event_achievements_screen.dart';

class MyAchievementsScreen extends StatefulWidget {
  const MyAchievementsScreen({super.key});

  @override
  State<MyAchievementsScreen> createState() => _MyAchievementsScreenState();
}

class _MyAchievementsScreenState extends State<MyAchievementsScreen> {
  late final AchievementService _service;
  List<Achievement> _items = const <Achievement>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = AchievementService();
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
      final items = await _service.getMyAchievements();
      if (mounted)
        setState(() {
          _items = items;
          _loading = false;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = error is ApiException ? error.message : error.toString();
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrioText('My achievements'),
        actions: <Widget>[
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: BrioText(_error!, textAlign: TextAlign.center),
              ),
            )
          : _items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.workspace_premium_outlined,
                      size: 54,
                      color: AppColors.textSecondary,
                    ),
                    SizedBox(height: 14),
                    BrioText(
                      'No verified achievements yet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 8),
                    BrioText(
                      'Official achievements issued after BRIMX events will appear here automatically.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, index) => InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _showDetails(_items[index]),
                  child: AchievementCard(achievement: _items[index]),
                ),
              ),
            ),
    );
  }

  void _showDetails(Achievement item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.verified, color: Color(0xFF187A3D)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: const BrioText(
                      'BRIMX Verified',
                      style: TextStyle(
                        color: Color(0xFF187A3D),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              BrioText(
                item.officialTitle,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              _Detail('Type', item.typeLabel),
              _Detail('Date won', item.formattedDate),
              _Detail('Issued by', item.issuingOrganization),
              _Detail('Certified by', item.certifyingOrganization),
              if (item.division != null) _Detail('Division', item.division!),
              if (item.competitionWeight != null)
                _Detail(
                  'Competition weight',
                  '${item.competitionWeight!.toStringAsFixed(1)} ${item.competitionWeightUnit.toLowerCase()}',
                ),
              if (item.opponentName != null)
                _Detail('Opponent', item.opponentName!),
              if (item.notes != null) _Detail('Official notes', item.notes!),
              const SizedBox(height: 12),
              BrioText(
                tr(
                  'Verification ID: ${item.achievementId}',
                  'ID de verificación: ${item.achievementId}',
                ),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
        const SizedBox(height: 3),
        BrioText(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}
