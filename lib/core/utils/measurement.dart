class Measurement {
  const Measurement._();

  static const double poundsPerKilogram = 2.2046226218;

  static double kilogramsToPounds(double kilograms) =>
      kilograms * poundsPerKilogram;

  static double poundsToKilograms(double pounds) => pounds / poundsPerKilogram;

  static String formatWeight(
    double kilograms, {
    required String unit,
    int fractionDigits = 1,
  }) {
    final normalized = unit.trim().toUpperCase();
    final value = normalized == 'LB' ? kilogramsToPounds(kilograms) : kilograms;
    final suffix = normalized == 'LB' ? 'lb' : 'kg';
    return '${value.toStringAsFixed(fractionDigits)} $suffix';
  }
}
