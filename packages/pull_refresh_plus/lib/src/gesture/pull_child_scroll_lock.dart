import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Internal wrapper that keeps the child mounted and may overlay a drag/wheel
/// absorber while a pull gesture or task holds the child.
class PullChildScrollLock extends StatelessWidget {
  const PullChildScrollLock({
    super.key,
    required this.blocking,
    required this.child,
  });

  final bool blocking;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      child,
      if (blocking) const Positioned.fill(child: PullChildScrollBlocker()),
    ],
  );
}

/// Internal overlay absorbing child drags and wheel signals. Taps still pass
/// through because drag recognizers reject on pointer up.
class PullChildScrollBlocker extends StatelessWidget {
  const PullChildScrollBlocker({super.key});

  static void _absorbSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(event, (_) {});
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerSignal: _absorbSignal,
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onVerticalDragUpdate: (_) {},
      onHorizontalDragUpdate: (_) {},
    ),
  );
}
