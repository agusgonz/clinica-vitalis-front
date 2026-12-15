import 'package:flutter/foundation.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Centralized logger instance for Clínica Vitalis based on Talker.
class AppLogger {
  AppLogger._();

  static final Talker instance = TalkerFlutter.init(
    settings: TalkerSettings(useConsoleLogs: kDebugMode, maxHistoryItems: 100),
  );

  static void info(String message) => instance.info(message);
  static void warning(String message) => instance.warning(message);
  static void error(String message, [Object? error, StackTrace? stackTrace]) =>
      instance.error(message, error, stackTrace);
  static void debug(String message) => instance.debug(message);
}
