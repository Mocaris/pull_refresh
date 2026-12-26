// Adapted from EasyRefresh and SmartRefresher Classic indicators; see THIRD_PARTY_NOTICES.md.
import 'package:flutter/material.dart' show CircularProgressIndicator;
import 'package:flutter/widgets.dart';

import '../indicator.dart';
import 'indicator_support.dart';

/// Classic arrow, status text and progress spinner for either edge.
mixin ClassicAppearance on PullRefreshIndicator {
  IconData get arrow;
  Color? get color;

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) {
    if (state.resultIcon != null) {
      return TextIndicatorResult(state: state, color: color);
    }
    return Center(
      child: Flex(
        direction: state.axis == Axis.horizontal
            ? Axis.vertical
            : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 22,
            child: state.isRunning
                ? CircularProgressIndicator(strokeWidth: 2, color: color)
                : AnimatedRotation(
                    turns: state.phase == PullRefreshPhase.armed ? -.5 : 0,
                    duration: indicatorDuration(context),
                    child: Transform.rotate(
                      angle: state.axisRotation,
                      child: Icon(arrow, color: color),
                    ),
                  ),
          ),
          SizedBox(
            width: state.axis == Axis.vertical ? 8 : 0,
            height: state.axis == Axis.horizontal ? 8 : 0,
          ),
          Flexible(
            child: Text(state.label, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
