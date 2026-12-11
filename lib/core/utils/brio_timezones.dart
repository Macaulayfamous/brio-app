import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../localization/app_locale.dart';

/// Event timezones: stored as the IANA id (e.g. America/Tijuana), shown as a
/// friendly city + region with today's UTC offset, so DST is always right
/// (no fixed "PST" labels).
class BrioTimezones {
  BrioTimezones._();

  static bool _ready = false;

  static void _init() {
    if (_ready) return;
    tzdata.initializeTimeZones();
    _ready = true;
  }

  /// IANA id -> (English region, Spanish region).
  static const Map<String, (String, String)> regions = {
    'America/Tijuana': (
      'Tijuana (Pacific Time)',
      'Tijuana (hora del Pacífico)',
    ),
    'America/Hermosillo': ('Hermosillo (Sonora)', 'Hermosillo (Sonora)'),
    'America/Mazatlan': (
      'Mazatlán (Mexican Pacific)',
      'Mazatlán (Pacífico mexicano)',
    ),
    'America/Chihuahua': ('Chihuahua', 'Chihuahua'),
    'America/Mexico_City': (
      'Mexico City (Central Time)',
      'Ciudad de México (hora del Centro)',
    ),
    'America/Monterrey': (
      'Monterrey (Central Time)',
      'Monterrey (hora del Centro)',
    ),
    'America/Merida': ('Mérida (Central Time)', 'Mérida (hora del Centro)'),
    'America/Cancun': ('Cancún (Southeast Time)', 'Cancún (hora del Sureste)'),
    'America/Los_Angeles': (
      'Los Angeles (US Pacific)',
      'Los Ángeles (Pacífico EE. UU.)',
    ),
    'America/Phoenix': ('Phoenix (Arizona)', 'Phoenix (Arizona)'),
    'America/Denver': ('Denver (US Mountain)', 'Denver (Montaña EE. UU.)'),
    'America/Chicago': ('Chicago (US Central)', 'Chicago (Centro EE. UU.)'),
    'America/New_York': ('New York (US Eastern)', 'Nueva York (Este EE. UU.)'),
    'UTC': ('UTC (coordinated universal time)', 'UTC (tiempo universal)'),
  };

  /// The phone's own timezone; no location permission needed.
  static Future<String?> deviceZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      final id = info.identifier.trim();
      return id.isEmpty ? null : id;
    } catch (_) {
      return null;
    }
  }

  /// "UTC−06:00" for the zone right now (accounts for daylight saving).
  static String offsetLabel(String id) {
    try {
      _init();
      final now = tz.TZDateTime.now(tz.getLocation(id));
      final minutes = now.timeZoneOffset.inMinutes;
      final sign = minutes < 0 ? '−' : '+';
      final abs = minutes.abs();
      final h = (abs ~/ 60).toString().padLeft(2, '0');
      final m = (abs % 60).toString().padLeft(2, '0');
      return 'UTC$sign$h:$m';
    } catch (_) {
      return id == 'UTC' ? 'UTC+00:00' : '';
    }
  }

  static String label(String id) {
    final r = regions[id];
    final name = r == null
        ? id.split('/').last.replaceAll('_', ' ')
        : tr(r.$1, r.$2);
    final off = offsetLabel(id);
    return off.isEmpty ? name : '$name · $off';
  }

  /// Zones to offer: the known list plus the device/current zone if missing.
  static List<String> options({String? include}) => [
    ...regions.keys,
    if (include != null && include.isNotEmpty && !regions.containsKey(include))
      include,
  ];
}

/// Opens the visual clock first (PR-UAT-005). Keyboard entry stays available
/// from the picker's keyboard icon. Spanish uses 24-hour time so 22:00 and
/// 23:00 are accepted; English follows the phone's 12/24-hour setting.
Future<TimeOfDay?> pickBrioTime(BuildContext context, TimeOfDay initial) {
  final force24 = AppLocaleController.instance.isSpanish;
  return showTimePicker(
    context: context,
    initialTime: initial,
    initialEntryMode: TimePickerEntryMode.dial,
    builder: (context, child) => force24
        ? MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          )
        : child!,
  );
}
