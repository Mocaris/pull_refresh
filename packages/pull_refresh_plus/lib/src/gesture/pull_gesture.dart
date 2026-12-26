import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Tracks the active pointer, axis and visual velocity for one pull gesture.
class PullGesture {
  final Set<int> _pointers = {};
  int? pointer;
  Offset _start = Offset.zero;
  Offset _previous = Offset.zero;
  Axis? _axis;
  VelocityTracker? _visualTracker;

  /// Visual pull velocity in pixels per second along the main axis.
  double get velocity => _visualTracker?.getVelocity().pixelsPerSecond.dy ?? 0;

  /// Records the current damped visual offset for release velocity tracking.
  void recordVisual(Duration timeStamp, double offset) =>
      _visualTracker?.addPosition(timeStamp, Offset(0, offset));

  /// Registers a pointer and returns true when it is the first active pointer.
  bool addPointer(PointerDownEvent event) {
    _pointers.add(event.pointer);
    return _pointers.length == 1;
  }

  /// Starts tracking pan movement for the given pointer.
  void start(PointerDownEvent event) {
    pointer = event.pointer;
    _start = _previous = event.position;
    _axis = null;
    _visualTracker = VelocityTracker.withKind(event.kind);
  }

  /// Returns the movement delta after slop and locks to the primary axis.
  double delta(PointerMoveEvent event, {Axis axis = Axis.vertical}) {
    if (event.pointer != pointer) return 0;
    final step = event.position - _previous;
    var delta = axis == Axis.vertical ? step.dy : step.dx;
    _previous = event.position;
    if (_axis == null) {
      final movement = event.position - _start;
      if (movement.distance <= kTouchSlop) return 0;
      _axis = movement.dy.abs() > movement.dx.abs()
          ? Axis.vertical
          : Axis.horizontal;
      final primary = axis == Axis.vertical ? movement.dy : movement.dx;
      delta = primary.sign * math.max(0, primary.abs() - kTouchSlop);
    }
    return _axis == axis ? delta : 0;
  }

  /// Removes a pointer and returns true when it was the tracked pointer.
  bool removePointer(int id) {
    _pointers.remove(id);
    return id == pointer;
  }

  /// Stops tracking the current pointer (e.g. after cancellation or task start).
  void cancel() {
    pointer = null;
    _axis = null;
  }
}
