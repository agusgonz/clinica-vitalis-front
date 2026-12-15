/// Utility to format clinical synchronization timestamps.
///
/// Generates the canonical format:
/// `"Última sincronización: DD/MM/AAAA a las HH:MM hs"`.
class SyncTimeFormatter {
  const SyncTimeFormatter._();

  /// Formats [timestamp] into `"Última sincronización: DD/MM/AAAA a las HH:MM hs"`.
  static String format(DateTime timestamp) {
    final day = timestamp.day.toString().padLeft(2, '0');
    final month = timestamp.month.toString().padLeft(2, '0');
    final year = timestamp.year.toString().padLeft(4, '0');
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return 'Última sincronización: $day/$month/$year a las $hour:$minute hs';
  }
}
