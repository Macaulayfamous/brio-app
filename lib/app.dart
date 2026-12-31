import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/localization/app_locale.dart';
import 'core/theme/app_theme.dart';
import 'core/ui/responsive.dart';
import 'features/auth/screens/splash_screen.dart';
import 'features/social/widgets/post_upload_bar.dart';

class BrioApp extends StatefulWidget {
  const BrioApp({super.key});

  @override
  State<BrioApp> createState() => _BrioAppState();
}

class _BrioAppState extends State<BrioApp> {
  final AppLocaleController _locale = AppLocaleController.instance;

  @override
  void initState() {
    super.initState();
    _locale.addListener(_refresh);
  }

  @override
  void dispose() {
    _locale.removeListener(_refresh);
    super.dispose();
  }

  /// Switching language must update every screen right away, including the
  /// ones already open underneath. Text comes from tr()/translateUi(), which
  /// read the current language when a widget builds, so after the switch we
  /// ask every widget in the app to build once more. Navigation, scroll
  /// positions and typed text are kept.
  void _refresh() {
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      void rebuild(Element element) {
        element.markNeedsBuild();
        element.visitChildren(rebuild);
      }

      (context as Element).visitChildren(rebuild);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BRIMX',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: _locale.locale,
      supportedLocales: const [Locale('es', 'MX'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Same layout rules on every device: phones full width, tablets in a
      // centred column, system font size capped so screens never break.
      // The post-upload bar floats above every screen (UAT V3-003), so people
      // keep using the app while a post finishes in the background.
      builder: (context, child) => Stack(
        children: [
          Positioned.fill(child: BrioResponsiveFrame(child: child)),
          const PostUploadOverlay(),
        ],
      ),
      home: const SplashScreen(),
    );
  }
}
