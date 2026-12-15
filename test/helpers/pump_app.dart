import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

extension PumpAppExtension on WidgetTester {
  /// Renders [widget] wrapped inside a [MaterialApp] and [Scaffold] so that
  /// inherited widgets like [Theme], [Directionality], [MediaQuery], and
  /// [ScaffoldMessenger] (for toasts/snackbars) are available.
  ///
  /// Uses a wide/tall surface (800x1200) by default to accommodate Flutter's
  /// wide monospace test font (Ahem) without false RenderFlex overflows.
  Future<void> pumpApp(
    Widget widget, {
    Size surfaceSize = const Size(800, 1200),
  }) async {
    await binding.setSurfaceSize(surfaceSize);
    addTearDown(() => binding.setSurfaceSize(null));

    await pumpWidget(MaterialApp(home: Scaffold(body: widget)));
  }
}
