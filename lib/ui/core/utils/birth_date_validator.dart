/// Shared utility to validate and parse patient birth dates (`DD/MM/AAAA`).
class BirthDateValidator {
  const BirthDateValidator._();

  /// Minimum accepted birth year.
  static const int minYear = 1900;

  /// Error message shown when the birth date field is empty.
  static const String emptyErrorMessage = 'Ingrese la fecha de nacimiento';

  /// Error message shown when the birth date does not match `DD/MM/AAAA`.
  static const String invalidFormatErrorMessage =
      'Formato inválido. Usá DD/MM/AAAA';

  /// Error message shown when the calendar date is invalid or in the future.
  static const String invalidDateErrorMessage = 'Fecha de nacimiento inválida';

  static final RegExp _dmyPattern = RegExp(
    r'^(\d{1,2})\s*[/-]\s*(\d{1,2})\s*[/-]\s*(\d{4})$',
  );
  static final RegExp _isoPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})');

  /// Parses [value] in `DD/MM/AAAA`, `DD-MM-AAAA`, or `AAAA-MM-DD` format.
  ///
  /// Returns `null` if the string does not match a valid calendar date
  /// between [minYear] and today.
  static DateTime? parse(String? value, {DateTime? now}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;

    int? day;
    int? month;
    int? year;

    final dmyMatch = _dmyPattern.firstMatch(trimmed);
    if (dmyMatch != null) {
      day = int.tryParse(dmyMatch.group(1)!);
      month = int.tryParse(dmyMatch.group(2)!);
      year = int.tryParse(dmyMatch.group(3)!);
    } else {
      final isoMatch = _isoPattern.firstMatch(trimmed);
      if (isoMatch != null) {
        year = int.tryParse(isoMatch.group(1)!);
        month = int.tryParse(isoMatch.group(2)!);
        day = int.tryParse(isoMatch.group(3)!);
      }
    }

    if (day == null || month == null || year == null) return null;
    if (year < minYear || month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }

    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }

    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    if (parsed.isAfter(today)) {
      return null;
    }

    return parsed;
  }

  /// Validates [value] and returns a descriptive error message, or `null` if valid.
  static String? validate(String? value, {DateTime? now}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return emptyErrorMessage;
    }

    final matchesSupportedPattern =
        _dmyPattern.hasMatch(trimmed) || _isoPattern.hasMatch(trimmed);
    if (!matchesSupportedPattern) {
      return invalidFormatErrorMessage;
    }

    if (parse(trimmed, now: now) == null) {
      return invalidDateErrorMessage;
    }

    return null;
  }

  /// Formats [date] as `DD/MM/AAAA`.
  static String formatDisplay(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }
}
