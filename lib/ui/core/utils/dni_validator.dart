/// Shared utility to validate and normalize the Argentine National Identity Document (DNI).
///
/// Centralizes the format validation business rule (numeric, between 7 and 8 digits,
/// allowing optional dot thousands separators) following the DRY principle.
class DniValidator {
  const DniValidator._();

  /// Minimum number of digits allowed for a valid Argentine DNI.
  static const int minDniLength = 7;

  /// Maximum number of digits allowed for a valid Argentine DNI.
  static const int maxDniLength = 8;

  /// Error message shown when the DNI field is empty.
  static const String emptyErrorMessage = 'Ingrese el DNI';

  /// Error message shown when the DNI contains letters or non-numeric symbols.
  static const String nonNumericErrorMessage =
      'El DNI debe contener solo números';

  /// Error message shown when the digit count is outside the 7 to 8 range.
  static const String invalidLengthErrorMessage =
      'El DNI debe tener entre 7 y 8 dígitos numéricos';

  static final RegExp _digitsOnlyPattern = RegExp(r'^\d+$');
  static final RegExp _invalidDotPlacementPattern = RegExp(r'(^\.|\.$|\.\.)');

  /// Extracts the string without whitespace or thousands-separator dots.
  static String normalize(String value) {
    return value.trim().replaceAll('.', '').replaceAll(' ', '');
  }

  /// Validates Argentine DNI format in real time or on form submission.
  ///
  /// Returns `null` if the DNI is valid (numeric and 7 to 8 digits),
  /// or the corresponding descriptive error message.
  static String? validate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return emptyErrorMessage;
    }

    final trimmed = value.trim();
    if (_invalidDotPlacementPattern.hasMatch(trimmed)) {
      return nonNumericErrorMessage;
    }

    final normalized = trimmed.replaceAll('.', '');
    if (!_digitsOnlyPattern.hasMatch(normalized)) {
      return nonNumericErrorMessage;
    }

    if (normalized.length < minDniLength || normalized.length > maxDniLength) {
      return invalidLengthErrorMessage;
    }

    return null;
  }

  /// Returns `true` if [value] matches the valid Argentine DNI format.
  static bool isValid(String? value) => validate(value) == null;
}
