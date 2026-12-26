import 'package:flutter/material.dart'
    show Card, CircularProgressIndicator, Icons;
import 'package:flutter/widgets.dart';

import 'indicator_state.dart';
import 'indicator_types.dart';
import 'indicators/indicator_support.dart';

/// Built-in card indicator used by the default header and footer.
class DefaultPullIndicator extends StatelessWidget {
  const DefaultPullIndicator({super.key, required this.state, this.idleIcon});

  final PullRefreshIndicatorState state;
  final IconData? idleIcon;

  @override
  Widget build(BuildContext context) => Center(
    child: Card(
      child: Padding(
        padding: EdgeInsets.all(state.axis == Axis.horizontal ? 8 : 12),
        child: Flex(
          direction: state.axis == Axis.horizontal
              ? Axis.vertical
              : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 20,
              child:
                  !state.isNoMore &&
                      (state.phase == PullRefreshPhase.ready ||
                          state.phase == PullRefreshPhase.processing ||
                          state.phase == PullRefreshPhase.drag ||
                          state.phase == PullRefreshPhase.armed)
                  ? CircularProgressIndicator(
                      key: ValueKey(
                        state.phase == PullRefreshPhase.ready ||
                                state.phase == PullRefreshPhase.processing
                            ? PullRefreshPhase.processing
                            : PullRefreshPhase.drag,
                      ),
                      strokeWidth: 2,
                      value:
                          state.phase == PullRefreshPhase.ready ||
                              state.phase == PullRefreshPhase.processing
                          ? null
                          : state.progress,
                    )
                  : Transform.rotate(
                      angle: state.phase == PullRefreshPhase.idle
                          ? state.axisRotation
                          : 0,
                      child: Icon(
                        state.isNoMore
                            ? Icons.done_all
                            : switch (state.result) {
                                PullRefreshResult.success => Icons.check,
                                PullRefreshResult.failure =>
                                  Icons.error_outline,
                                PullRefreshResult.noMore => Icons.done_all,
                                _ =>
                                  idleIcon ??
                                      (state.isHeader
                                          ? Icons.arrow_downward
                                          : Icons.arrow_upward),
                              },
                        key: ValueKey((
                          state.phase,
                          state.result,
                          state.noMore,
                        )),
                        size: 20,
                      ),
                    ),
            ),
            SizedBox(
              width: state.axis == Axis.vertical ? 8 : 0,
              height: state.axis == Axis.horizontal ? 8 : 0,
            ),
            Flexible(child: Text(state.label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    ),
  );
}
