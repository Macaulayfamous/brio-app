import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/viewer.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/screens/welcome_screen.dart';
import '../../dashboard/dashboard_screen.dart';
import '../../events/screens/organizer/organizer_events_screen.dart';
import '../../messaging/screens/messages_screen.dart';
import '../../event_documents/screens/safety_documents_screen.dart';
import '../../social/screens/social_feed_screen.dart';
import '../../home/brio_home_tabs.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/ui/brio_nav_bar.dart';
import '../../notifications/services/badge_counts.dart';
import '../../profile/profile_settings_editor.dart';
import '../models/organizer_profile.dart';

/// Promoter home: Home · Messages · Events · Safety · Profile.
class OrganizerHomeScreen extends StatefulWidget {
  const OrganizerHomeScreen({required this.profile, super.key});
  final OrganizerProfile profile;
  @override
  State<OrganizerHomeScreen> createState() => _OrganizerHomeScreenState();
}

class _OrganizerHomeScreenState extends State<OrganizerHomeScreen> {
  static const _home = 0, _messages = 1, _events = 2, _safety = 3, _profile = 4;

  int _index = _home;
  final ValueNotifier<int> _feedTop = ValueNotifier<int>(0);
  late OrganizerProfile _me = widget.profile;

  @override
  void initState() {
    super.initState();
    Viewer.set(
      userId: _me.userId,
      role: 'ORGANIZER',
      displayName: _me.displayName,
      avatarUrl: _me.profilePhotoUrl,
    );
    BadgeCounts.instance.addListener(_onBadges);
  }

  void _onBadges() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    BadgeCounts.instance.removeListener(_onBadges);
    _feedTop.dispose();
    super.dispose();
  }

  /// GT-UAT-002: promoters edit their own Configuration.
  Future<void> _openSettings() async {
    final p = _me;
    final saved = await Navigator.of(context).push<Map<String, dynamic>?>(
      MaterialPageRoute<Map<String, dynamic>?>(
        builder: (_) => ProfileSettingsEditor(
          title: tr('Settings', 'Configuración'),
          endpoint: '${ApiEndpoints.baseUrl}/organizers/profile/details',
          fields: [
            ProfileSettingField(
              key: 'organizationName',
              label: tr('Organization name', 'Nombre de la organización'),
              value: p.organizationName,
              required: true,
            ),
            ProfileSettingField(
              key: 'representativeName',
              label: tr('Representative', 'Representante'),
              value: p.representativeName,
              maxLength: 80,
            ),
            ProfileSettingField(
              key: 'phoneNumber',
              label: tr('Phone', 'Teléfono'),
              value: p.phoneNumber,
              maxLength: 25,
              keyboard: TextInputType.phone,
            ),
            ProfileSettingField(
              key: 'website',
              label: tr('Website', 'Sitio web'),
              value: p.website,
              maxLength: 200,
              keyboard: TextInputType.url,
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
    final photo = _me.profilePhotoUrl;
    setState(() {
      _me = OrganizerProfile.fromJson({...saved, 'profilePhotoUrl': photo});
    });
    Viewer.set(
      userId: _me.userId,
      role: 'ORGANIZER',
      displayName: _me.displayName,
      avatarUrl: _me.profilePhotoUrl,
    );
  }

  void _select(int index) {
    if (index == _home && _index == _home) {
      _feedTop.value++; // Second tap on Home: scroll to top.
      return;
    }
    setState(() => _index = index);
  }

  Future<void> _signOut() async {
    await SessionService.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  void _openDashboard() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (dashboardContext) {
          void go(int tab) {
            Navigator.pop(dashboardContext);
            _select(tab);
          }

          return DashboardScreen(
            onOpenProfile: () => _select(_profile),
            onOpenMessages: () => _select(_messages),
            onOpenEvents: () => _select(_events),
            onOpenSafety: () => _select(_safety),
            links: [
              DashboardLink(
                icon: Icons.mail_outline_rounded,
                label: tr('Messages', 'Mensajes'),
                onTap: () => go(_messages),
              ),
              DashboardLink(
                icon: Icons.event_outlined,
                label: tr('My events', 'Mis eventos'),
                onTap: () => go(_events),
              ),
              DashboardLink(
                icon: Icons.shield_outlined,
                label: tr('Safety & documents', 'Seguridad y documentos'),
                onTap: () => go(_safety),
              ),
              DashboardLink(
                icon: Icons.person_outline_rounded,
                label: tr('My profile', 'Mi perfil'),
                onTap: () => go(_profile),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      // BRIO-ECOM RF-005: Community / Events / BRIO Shop.
      BrioHomeTabs(
        community: (tabs) => SocialFeedScreen.forIdentity(
          identity: SocialFeedIdentity(
            userId: _me.userId,
            displayName: _me.displayName,
            role: _me.role,
            avatarUrl: _me.profilePhotoUrl,
          ),
          onRefreshProfile: () async {},
          onOpenDashboard: _openDashboard,
          onOpenMyProfile: () => _select(_profile),
          scrollToTop: _feedTop,
          homeTabs: tabs,
        ),
      ),
      MessagesScreen(currentUserId: _me.userId),
      const OrganizerEventsScreen(),
      const SafetyHubScreen(),
      SocialProfileScreen(
        userId: _me.userId,
        viewerUserId: _me.userId,
        embedded: true,
        onOpenSettings: _openSettings,
        onSignOut: _signOut,
      ),
    ];
    return PopScope(
      canPop: _index == _home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _index = _home);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          top: _index != _profile,
          child: IndexedStack(index: _index, children: pages),
        ),
        // GT-UAT-001: one-line labels on every screen width.
        bottomNavigationBar: BrioNavBar(
          selectedIndex: _index,
          onSelected: _select,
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
              icon: Icons.event_outlined,
              selectedIcon: Icons.event_rounded,
              label: tr('Events', 'Eventos'),
            ),
            BrioNavItem(
              icon: Icons.shield_outlined,
              selectedIcon: Icons.shield_rounded,
              label: tr('Safety', 'Seguridad'),
            ),
            BrioNavItem(
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
              label: tr('Profile', 'Perfil'),
            ),
          ],
        )
      ),
    );
  }
}
