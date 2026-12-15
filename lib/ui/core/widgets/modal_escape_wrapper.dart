import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Wraps modal content so pressing `Escape` closes the modal via [Navigator.maybePop].
class ModalEscapeWrapper extends StatelessWidget {
  const ModalEscapeWrapper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.maybePop(context),
      },
      child: Focus(autofocus: true, child: child),
    );
  }
}
