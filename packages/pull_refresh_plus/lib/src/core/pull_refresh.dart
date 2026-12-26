import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart' show CustomSemanticsAction;

import 'configuration.dart';
import '../controller/controller.dart';
import '../indicator/footer.dart';
import '../indicator/header.dart';
import '../indicator/indicator.dart';
import '../indicator/indicator_layout.dart';
import '../indicator/indicator_notifier.dart';
import '../indicator/styles/indicator_style_layout.dart';
import 'localizations.dart';
import '../scroll/pull_auto_load.dart';
import '../scroll/pull_content_probe.dart';
import '../controller/pull_controller_bridge.dart';
import '../scroll/pull_overlap_watcher.dart';
import 'pull_presenter.dart';
import 'pull_refresh_drag_engine.dart';
import 'pull_session.dart';
import 'refresh_physics.dart';
import '../gesture/pull_child_scroll_lock.dart';
import '../gesture/scroll_chain.dart';
import '../scroll/scroll_context.dart';
import '../secondary/secondary.dart';
import '../secondary/secondary_controller.dart';

part 'pull_refresh_state.dart';

/// Pull at the scroll start to refresh or at the end to load after the hit
/// scroll chain reaches its boundary. Works with static content, lists and [NestedScrollView].
///
/// The child keeps its own controllers, physics and gesture recognizers.
/// Hit ancestor scrollables also participate when placed inside a scroll view.
/// By default tasks use finger/stylus/primary mouse drags or the controller.
/// Opt-in auto loading also observes ballistic and programmatic scrolling.
/// Tasks finish with their Future.
/// Nested same-axis refresh containers defer to the hit inner container.
/// Standard same-axis child drags take precedence; use [PullRefreshIgnore]
/// to exclude regions with custom gesture recognizers.
class PullRefresh extends StatefulWidget {
  const PullRefresh({
    super.key,
    required this.child,
    this.onRefresh,
    this.onLoad,
    this.hasMore = true,
    this.controller,
    this.initialRefresh = false,
    this.autoLoadDistance,
    PullRefreshPhysics? physics,
    PullRefreshIndicator? header,
    PullRefreshIndicator? footer,
    this.labelBuilder,
    this.refreshSemanticLabel,
    this.loadSemanticLabel,
    this.secondaryHeader,
    this.triggerDistance = 80,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.allowChildScrollWhileProcessing = true,
  }) : physics = physics ?? const PullRefreshPhysics(),
       header = header ?? const PullRefreshHeader(),
       footer = footer ?? const PullRefreshFooter(),
       _inheritPhysics = physics == null,
       _inheritHeader = header == null,
       _inheritFooter = footer == null,
       assert(triggerDistance > 0 && triggerDistance < double.infinity),
       assert(
         autoLoadDistance == null ||
             (autoLoadDistance >= 0 && autoLoadDistance < double.infinity),
       );

  /// Content below the refresh container.
  final Widget child;

  /// Optional controller for programmatic tasks, reset and state snapshots.
  final PullRefreshController? controller;

  /// Runs [onRefresh] once after the first frame; ignored when [onRefresh] is
  /// null. Rebuilds do not re-trigger it.
  final bool initialRefresh;

  /// Opt-in loading when the active scroll chain is this close to its end.
  /// Includes user, ballistic and programmatic scrolling; no static-child loads.
  final double? autoLoadDistance;

  /// Explicit physics or the package fallback; inherited physics is resolved by State.
  final PullRefreshPhysics physics;
  final bool _inheritPhysics;
  final bool _inheritHeader;
  final bool _inheritFooter;

  /// Overrides the subtree label builder; return null for the configured
  /// localization or Chinese fallback.
  final PullRefreshLabelBuilder? labelBuilder;

  /// Overrides the localized accessibility action label for refresh.
  final String? refreshSemanticLabel;

  /// Overrides the localized accessibility action label for load more.
  final String? loadSemanticLabel;

  /// Header two-level (secondary) page configuration; falls back to the
  /// enclosing [PullRefreshConfiguration.secondaryHeader].
  final PullRefreshSecondary? secondaryHeader;

  /// Match the child scroll view; the header is at the scroll start.
  final Axis scrollDirection;

  /// Flips the main-axis scroll direction while keeping the header at the
  /// content's logical start.
  final bool reverse;

  /// Whether the child can still be scrolled while a refresh/load task is
  /// active. When false, child drags and scroll-wheel signals are absorbed from
  /// the start of a pull through the task's result, ending hooks and
  /// retraction; taps still reach the child. During any active pull gesture
  /// (before the pointer lifts) the child is also kept from scrolling so a
  /// reversed drag cancels the pull instead of scrolling the content.
  final bool allowChildScrollWhileProcessing;

  /// Return success/failure; a legacy void result means success.
  final PullRefreshCallback? onRefresh;

  /// Returning noMore locks loading until a successful refresh or hasMore reset.
  /// The footer still follows pull gestures and its visibility while locked.
  final PullRefreshCallback? onLoad;

  /// Enables the load edge; false disables loading regardless of noMore.
  final bool hasMore;

  /// Explicit header or the package fallback; inherited values are resolved by State.
  final PullRefreshIndicator header;

  /// Explicit footer or the package fallback; inherited values are resolved by State.
  final PullRefreshIndicator footer;

  /// Finger distance beyond the scroll boundary, excluding touch slop.
  final double triggerDistance;

  @override
  State<PullRefresh> createState() => _PullRefreshState();
}
