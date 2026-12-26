import 'package:flutter/widgets.dart';
import '../indicator.dart';
import 'indicator_support.dart';

/// Projects core phases onto the original scene animations without a second clock.
class SceneIndicatorView extends StatelessWidget {
  const SceneIndicatorView({
    super.key,
    required this.state,
    required this.builder,
  });
  final PullRefreshIndicatorState state;
  final Widget Function(BuildContext, PullRefreshPhase, bool) builder;

  @override
  Widget build(BuildContext context) {
    final phase =
        state.isNoMore &&
            (state.phase == PullRefreshPhase.idle ||
                state.phase == PullRefreshPhase.drag ||
                state.phase == PullRefreshPhase.armed)
        ? PullRefreshPhase.ending
        : state.phase == PullRefreshPhase.retracting
        ? (state.result == PullRefreshResult.none
              ? PullRefreshPhase.idle
              : PullRefreshPhase.ending)
        : state.phase;
    return Semantics(
      label: state.label,
      child: builder(
        context,
        phase,
        state.disableAnimations ||
            (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
            (state.isNoMore && state.visualOffset == 0),
      ),
    );
  }
}
