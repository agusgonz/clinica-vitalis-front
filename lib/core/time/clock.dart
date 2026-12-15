/// Injectable abstraction for the current time, enabling deterministic unit tests.
abstract class Clock {
  const Clock();

  /// Returns the current date and time.
  DateTime now();

  /// Allows invoking the instance directly as a function (`clock()`).
  DateTime call() => now();

  /// Default system clock instance.
  static const Clock system = SystemClock();

  /// Factory for creating a clock with a fixed date (for deterministic tests).
  static Clock fixed(DateTime fixedTime) => FixedClock(fixedTime);
}

/// System-based clock implementation (`DateTime.now()`).
class SystemClock extends Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}

/// Clock implementation with an immutable fixed date (for deterministic tests).
class FixedClock extends Clock {
  const FixedClock(this._fixedTime);

  final DateTime _fixedTime;

  @override
  DateTime now() => _fixedTime;
}
