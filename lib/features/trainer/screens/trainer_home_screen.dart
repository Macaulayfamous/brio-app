import '../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/services/viewer.dart';
import '../../events/screens/organizer/organizer_events_screen.dart';
import '../../dashboard/dashboard_screen.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/language_selector.dart';
import '../../auth/screens/welcome_screen.dart';
import '../../events/screens/trainer/trainer_event_match_approvals_screen.dart';
import '../../trainer_relationships/screens/trainer_relationships_screen.dart';
import '../../social/screens/social_feed_screen.dart';
import '../../home/brio_home_tabs.dart';
import '../../messaging/screens/messages_screen.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/ui/brio_nav_bar.dart';
import '../../notifications/services/badge_counts.dart';
import '../../profile/profile_settings_editor.dart';
import '../models/trainer_profile.dart';
import '../services/trainer_pending_counts.dart';
import 'trainer_match_approvals_screen.dart';

class TrainerHomeScreen extends StatefulWidget {
  const TrainerHomeScreen({required this.initialProfile, super.key});

  final TrainerProfile initialProfile;

  @override
  State<TrainerHomeScreen> createState() {
    return _TrainerHomeScreenState();
  }
}

class _TrainerHomeScreenState extends State<TrainerHomeScreen> {
  static const _home = 0, _messages = 1, _boxers = 2, _approvals = 3, _me = 4;

  late TrainerProfile _profile;
  int _selectedIndex = _home;
  final ValueNotifier<int> _feedTop = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    Viewer.set(
      userId: _profile.userId,
      role: 'TRAINER',
      displayName: _profile.displayName,
      avatarUrl: _profile.profilePhotoUrl,
    );
    // GT-UAT-004: team requests and approvals badge the bottom bar; they
    // refresh whenever the bell count refreshes (new alert, app resume, 60 s).
    TrainerPendingCounts.instance.addListener(_onCounts);
    BadgeCounts.instance.addListener(_onBell);
    TrainerPendingCounts.instance.refresh();
  }

  void _onCounts() {
    if (mounted) setState(() {});
  }

  void _onBell() {
    TrainerPendingCounts.instance.refresh();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    TrainerPendingCounts.instance.removeListener(_onCounts);
    BadgeCounts.instance.removeListener(_onBell);
    _feedTop.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    TrainerPendingCounts.instance.clear();
    await SessionService.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  void _selectPage(int index) {
    if (index == _home && _selectedIndex == _home) {
      _feedTop.value++;
      return;
    }
    setState(() => _selectedIndex = index);
    if (index == _boxers || index == _approvals) {
      TrainerPendingCounts.instance.refresh();
    }
  }

  void _openSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _TrainerSettingsPage(
          profile: _profile,
          onSignOut: _signOut,
          onSaved: (updated) {
            if (!mounted) return;
            setState(() => _profile = updated);
            Viewer.set(
              userId: updated.userId,
              role: 'TRAINER',
              displayName: updated.displayName,
              avatarUrl: updated.profilePhotoUrl,
            );
          },
        ),
      ),
    );
  }

  void _openDashboard() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (dashboardContext) {
          void go(int tab) {
            Navigator.pop(dashboardContext);
            _selectPage(tab);
          }

          final counts = TrainerPendingCounts.instance;
          return DashboardScreen(
            onOpenProfile: () => _selectPage(_me),
            onOpenMessages: () => _selectPage(_messages),
            onOpenApprovals: () => _selectPage(_approvals),
            onOpenBoxers: () => _selectPage(_boxers),
            links: [
              DashboardLink(
                icon: Icons.groups_2_outlined,
                label: tr('My boxers', 'Mis boxeadores'),
                badge: counts.teamRequests,
                onTap: () => go(_boxers),
              ),
              DashboardLink(
                icon: Icons.how_to_reg_rounded,
                label: tr('Approvals', 'Aprobaciones'),
                badge: counts.approvals,
                onTap: () => go(_approvals),
              ),
              // PR-UAT-V3-001: trainers organize and publish their own events
              // (sparring days, gym shows); published events go to the feed.
              DashboardLink(
                icon: Icons.event_outlined,
                label: tr('My events', 'Mis eventos'),
                onTap: () {
                  Navigator.pop(dashboardContext);
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        backgroundColor: AppColors.background,
                        appBar: AppBar(
                          backgroundColor: AppColors.background,
                          surfaceTintColor: AppColors.background,
                          toolbarHeight: 44,
                        ),
                        body: const OrganizerEventsScreen(),
                      ),
                    ),
                  );
                },
              ),
              DashboardLink(
                icon: Icons.mail_outline_rounded,
                label: tr('Messages', 'Mensajes'),
                onTap: () => go(_messages),
              ),
              DashboardLink(
                icon: Icons.person_outline_rounded,
                label: tr('My profile', 'Mi perfil'),
                onTap: () => go(_me),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      // BRIO-ECOM RF-005: Community / Events / BRIO Shop.
      BrioHomeTabs(
        community: (tabs) => SocialFeedScreen.forIdentity(
          identity: SocialFeedIdentity(
            userId: _profile.userId,
            displayName: _profile.displayName,
            role: _profile.role,
            avatarUrl: _profile.profilePhotoUrl,
          ),
          onRefreshProfile: () async {},
          onOpenDashboard: _openDashboard,
          onOpenMyProfile: () => _selectPage(_me),
          scrollToTop: _feedTop,
          homeTabs: tabs,
        ),
      ),
      MessagesScreen(currentUserId: _profile.userId),
      const TrainerRelationshipsScreen(viewerRole: 'trainer'),
      // Not const: rebuilt so its pending counts stay current.
      _TrainerApprovalsHub(),
      SocialProfileScreen(
        userId: _profile.userId,
        viewerUserId: _profile.userId,
        embedded: true,
        onOpenSettings: _openSettings,
        onSignOut: _signOut,
      ),
    ];

    return PopScope(
      canPop: _selectedIndex == _home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selectedIndex = _home);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          top: _selectedIndex != _me,
          child: IndexedStack(index: _selectedIndex, children: pages),
        ),
        // GT-UAT-001: labels never wrap ("Aprobaciones" stays on one line).
        bottomNavigationBar: BrioNavBar(
          selectedIndex: _selectedIndex,
          onSelected: _selectPage,
          items: [
            BrioNavItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
              label: tr('Home', 'Inicio'),
            ),
            BrioNavItem(
              icon: Icons.forum_outlined,
              selectedIcon: Icons.forum_rounded,
              label: tr('Messages', 'Mensajes'),
              badge: BadgeCounts.instance.messages,
            ),
            BrioNavItem(
              icon: Icons.groups_2_outlined,
              selectedIcon: Icons.groups_2_rounded,
              label: tr('Boxers', 'Boxeadores'),
              badge: TrainerPendingCounts.instance.teamRequests,
            ),
            BrioNavItem(
              icon: Icons.how_to_reg_outlined,
              selectedIcon: Icons.how_to_reg_rounded,
              label: tr('Approvals', 'Aprobaciones'),
              badge: TrainerPendingCounts.instance.approvals,
            ),
            BrioNavItem(
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
              label: tr('Profile', 'Perfil'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrainerApprovalsHub extends StatelessWidget {
  const _TrainerApprovalsHub();

  Future<void> _openDirectApprovals(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return const TrainerMatchApprovalsScreen();
        },
      ),
    );
    TrainerPendingCounts.instance.refresh();
  }

  Future<void> _openEventApprovals(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) {
          return const TrainerEventMatchApprovalsScreen();
        },
      ),
    );
    TrainerPendingCounts.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        const BrioText(
          'Approvals',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 6),

        const BrioText(
          'Review every match involving your connected boxers.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.45,
          ),
        ),

        const SizedBox(height: 24),

        _ApprovalTypeCard(
          icon: Icons.sports_mma_outlined,
          count: TrainerPendingCounts.instance.directApprovals,
          title: 'Direct match requests',
          subtitle: 'Review matches proposed directly between boxers.',
          buttonLabel: 'View direct approvals',
          onTap: () {
            _openDirectApprovals(context);
          },
        ),

        const SizedBox(height: 14),

        _ApprovalTypeCard(
          icon: Icons.event_available_outlined,
          count: TrainerPendingCounts.instance.eventApprovals,
          title: 'Event match approvals',
          subtitle: tr(
            'Approve event registrations and bouts of your boxers.',
            'Aprueba los registros a eventos y combates de tus boxeadores.',
          ),
          buttonLabel: 'View event approvals',
          onTap: () {
            _openEventApprovals(context);
          },
        ),

        const SizedBox(height: 22),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              SizedBox(width: 10),
              Expanded(
                child: BrioText(
                  'A match only becomes confirmed after every required trainer approves it.',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 10.5,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ApprovalTypeCard extends StatelessWidget {
  const _ApprovalTypeCard({
    required this.icon,
    this.count = 0,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onTap,
  });

  final IconData icon;
  final int count;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: CountBadge(
                  count: count,
                  child: Icon(icon, color: AppColors.primary, size: 23),
                ),
              ),

              const SizedBox(height: 14),

              BrioText(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 6),

              BrioText(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  height: 1.45,
                ),
              ),

              const SizedBox(height: 15),

              Row(
                children: [
                  Flexible(
                    child: BrioText(
                      buttonLabel,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primary,
                    size: 17,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// GT-UAT-002: Configuration with an editor that saves to the server.
class _TrainerSettingsPage extends StatefulWidget {
  const _TrainerSettingsPage({
    required this.profile,
    required this.onSignOut,
    required this.onSaved,
  });

  final TrainerProfile profile;
  final Future<void> Function() onSignOut;
  final ValueChanged<TrainerProfile> onSaved;

  @override
  State<_TrainerSettingsPage> createState() => _TrainerSettingsPageState();
}

class _TrainerSettingsPageState extends State<_TrainerSettingsPage> {
  late TrainerProfile _profile = widget.profile;

  Future<void> _edit() async {
    final p = _profile;
    final saved = await Navigator.of(context).push<Map<String, dynamic>?>(
      MaterialPageRoute<Map<String, dynamic>?>(
        builder: (_) => ProfileSettingsEditor(
          title: tr('Edit profile', 'Editar perfil'),
          endpoint: '${ApiEndpoints.baseUrl}/trainers/profile/details',
          fields: [
            ProfileSettingField(
              key: 'fullName',
              label: tr('Full name', 'Nombre completo'),
              value: p.fullName,
              maxLength: 80,
              required: true,
            ),
            ProfileSettingField(
              key: 'gym',
              label: tr('Gym', 'Gimnasio'),
              value: p.gym,
            ),
            ProfileSettingField(
              key: 'city',
              label: tr('City', 'Ciudad'),
              value: p.city,
              maxLength: 80,
            ),
            ProfileSettingField(
              key: 'state',
              label: tr('State', 'Estado'),
              value: p.state,
              maxLength: 80,
            ),
            ProfileSettingField(
              key: 'country',
              label: tr('Country', 'País'),
              value: p.country,
              maxLength: 80,
            ),
            ProfileSettingField(
              key: 'yearsExperience',
              label: tr('Years of experience', 'Años de experiencia'),
              value: '${p.yearsExperience}',
              maxLength: 2,
              keyboard: TextInputType.number,
            ),
            ProfileSettingField(
              key: 'phoneNumber',
              label: tr('Phone', 'Teléfono'),
              value: p.phoneNumber,
              maxLength: 25,
              keyboard: TextInputType.phone,
              hint: tr(
                'Only your accepted boxers can call you',
                'Solo tus boxeadores aceptados pueden llamarte',
              ),
            ),
            ProfileSettingField(
              key: 'bio',
              label: tr('Bio', 'Biografía'),
              value: p.bio,
              maxLength: 500,
              lines: 4,
            ),
          ],
          readOnly: [
            MapEntry(tr('Verification', 'Verificación'), p.verificationStatus),
          ],
        ),
      ),
    );
    if (saved == null || !mounted) return;
    // Keep the signed photo link already on screen (the table stores a key).
    final updated = TrainerProfile.fromJson(
      saved,
    ).copyWith(profilePhotoUrl: _profile.profilePhotoUrl);
    setState(() => _profile = updated);
    widget.onSaved(updated);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: BrioText(tr('Settings', 'Configuración')),
      actions: [
        IconButton(
          tooltip: tr('Edit profile', 'Editar perfil'),
          onPressed: _edit,
          icon: const Icon(Icons.edit_outlined),
        ),
      ],
    ),
    body: _TrainerProfilePage(
      profile: _profile,
      onSignOut: widget.onSignOut,
      onEdit: _edit,
    ),
  );
}

class _TrainerProfilePage extends StatelessWidget {
  const _TrainerProfilePage({
    required this.profile,
    required this.onSignOut,
    this.onEdit,
  });

  final TrainerProfile profile;

  final Future<void> Function() onSignOut;

  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        BrioText(
          tr('Trainer profile', 'Perfil del entrenador'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 24),

        Center(child: _TrainerAvatar(profile: profile, radius: 44)),

        const SizedBox(height: 14),

        BrioText(
          profile.displayName,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 5),

        BrioText(
          profile.gym,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),

        const SizedBox(height: 18),

        if (onEdit != null)
          OutlinedButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
            label: BrioOneLine(tr('Edit profile', 'Editar perfil')),
          ),

        const SizedBox(height: 18),

        const LanguageSelectorTile(),

        const SizedBox(height: 24),

        _ProfileItem(label: 'Location', value: profile.location),

        _ProfileItem(
          label: 'Experience',
          value: '${profile.yearsExperience} years',
        ),

        _ProfileItem(label: 'Phone', value: profile.phoneNumber),

        _ProfileItem(label: 'Verification', value: profile.verificationStatus),

        if (profile.bio.isNotEmpty)
          _ProfileItem(label: 'Bio', value: profile.bio),

        const SizedBox(height: 28),

        OutlinedButton.icon(
          onPressed: onSignOut,
          icon: const Icon(Icons.logout_rounded),
          label: BrioOneLine(tr('Sign out', 'Cerrar sesión')),
        ),
      ],
    );
  }
}

class _TrainerAvatar extends StatelessWidget {
  const _TrainerAvatar({required this.profile, required this.radius});

  final TrainerProfile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final imageUrl = profile.profilePhotoUrl.trim();

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primary,

      backgroundImage: imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,

      child: imageUrl.isEmpty
          ? BrioText(
              profile.initials,
              style: TextStyle(
                color: AppColors.white,
                fontSize: radius * 0.55,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }
}

class _ProfileItem extends StatelessWidget {
  const _ProfileItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: BrioText(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ),

          const SizedBox(width: 18),

          Expanded(
            child: BrioText(
              value.trim().isEmpty ? 'Not set' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
