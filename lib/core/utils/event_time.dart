import '../localization/app_locale.dart';
import 'package:intl/intl.dart';

class EventTime {
  const EventTime._();

  static String display({
    required String date,
    required String time,
    required String timezone,
  }) {
    final parsed = DateTime.tryParse(
      '${date}T${time.isEmpty ? '00:00' : time}:00',
    );
    if (parsed == null) {
      return <String>[date, time].where((part) => part.isNotEmpty).join(' • ');
    }
    // UAT V2-007: day and month names follow the app language.
    final formatted = AppLocaleController.instance.isSpanish
        ? _spanishDate(parsed)
        : DateFormat('EEE, d MMM yyyy • HH:mm').format(parsed);
    return '$formatted ${shortZone(timezone)}';
  }

  static String shortZone(String timezone) {
    const aliases = <String, String>{
      'America/Mexico_City': 'CST/CDT',
      'America/Cancun': 'EST',
      'America/Tijuana': 'PST/PDT',
      'UTC': 'UTC',
    };
    return aliases[timezone] ?? timezone;
  }
}

String _spanishDate(DateTime d) {
  const days = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year} • $hh:$mm';
}
