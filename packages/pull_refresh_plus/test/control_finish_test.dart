import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

// Static appearance so a processing task does not spin an endless animation.
PullRefreshIndicator _indicator({PullRefreshIndicatorCallback? onEnd}) =>
    TestHeader(
      style: PullRefreshStyle.follow,
      onEnd: onEnd,
      builder: (_, state) => Text(state.label),
    );

void main() {
  group('initial refresh', () {
    testWidgets('runs onRefresh once after the first frame', (tester) async {
      var refreshes = 0;
      await _mount(
        tester,
        PullRefresh(
          initialRefresh: true,
          header: _indicator(),
          onRefresh: () {
            refreshes++;
            return PullRefreshResult.success;
          },
          child: const SizedBox.expand(),
        ),
      );
      await tester.pumpAndSettle();
      expect(refreshes, 1);
    });

    testWidgets('does nothing when onRefresh is null', (tester) async {
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          initialRefresh: true,
          footer: _indicator(),
          onLoad: () {
            loads++;
            return PullRefreshResult.success;
          },
          child: const SizedBox.expand(),
        ),
      );
      await tester.pumpAndSettle();
      expect(loads, 0);
    });

    testWidgets('does not re-trigger on rebuild', (tester) async {
      var refreshes = 0;
      late StateSetter update;
      await _mount(
        tester,
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return PullRefresh(
              initialRefresh: true,
              header: _indicator(),
              onRefresh: () {
                refreshes++;
                return PullRefreshResult.success;
              },
              child: const SizedBox.expand(),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      update(() {});
      await tester.pumpAndSettle();
      expect(refreshes, 1);
    });
  });

  group('controlled finish', () {
    testWidgets('stays processing until finishRefresh', (tester) async {
      final controller = PullRefreshController(controlFinishRefresh: true);
      addTearDown(controller.dispose);
      var started = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          header: _indicator(),
          onRefresh: () {
            started++;
            return PullRefreshResult.failure; // ignored while controlled
          },
          child: const SizedBox.expand(),
        ),
      );
      final task = controller.callRefresh();
      await tester.pumpAndSettle();
      expect(started, 1);
      expect(controller.headerState!.phase, PullRefreshPhase.processing);
      controller.finishRefresh();
      await tester.pumpAndSettle();
      await task;
      expect(controller.headerState!.phase, PullRefreshPhase.idle);
    });

    testWidgets('finishRefresh(failure) reports failure to onEnd', (
      tester,
    ) async {
      final controller = PullRefreshController(controlFinishRefresh: true);
      addTearDown(controller.dispose);
      PullRefreshResult? ended;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          header: _indicator(onEnd: (state) => ended = state.result),
          onRefresh: () async {},
          child: const SizedBox.expand(),
        ),
      );
      final task = controller.callRefresh();
      await tester.pumpAndSettle();
      controller.finishRefresh(PullRefreshResult.failure);
      await tester.pumpAndSettle();
      await task;
      expect(ended, PullRefreshResult.failure);
    });

    testWidgets('finishLoad(noMore) locks further loads', (tester) async {
      final controller = PullRefreshController(controlFinishLoad: true);
      addTearDown(controller.dispose);
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          footer: _indicator(),
          onLoad: () {
            loads++;
            return PullRefreshResult.success; // ignored while controlled
          },
          child: const SizedBox.expand(),
        ),
      );
      final task = controller.callLoad();
      await tester.pumpAndSettle();
      expect(controller.footerState!.phase, PullRefreshPhase.processing);
      controller.finishLoad(PullRefreshResult.noMore);
      await tester.pumpAndSettle();
      await task;
      expect(controller.footerState!.noMore, isTrue);
      await controller.callLoad();
      await tester.pumpAndSettle();
      expect(loads, 1);
    });

    testWidgets('finish is a no-op when not controlled', (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          footer: _indicator(),
          onLoad: () {
            loads++;
            return PullRefreshResult.success;
          },
          child: const SizedBox.expand(),
        ),
      );
      final task = controller.callLoad();
      await tester.pumpAndSettle();
      await task;
      expect(loads, 1);
      controller.finishLoad(PullRefreshResult.noMore);
      await tester.pump();
      expect(controller.footerState!.noMore, isFalse);
    });

    testWidgets('disposing a pending controlled task completes cleanly', (
      tester,
    ) async {
      final controller = PullRefreshController(controlFinishRefresh: true);
      var refreshes = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          header: _indicator(),
          onRefresh: () {
            refreshes++;
            return PullRefreshResult.success;
          },
          child: const SizedBox.expand(),
        ),
      );
      final task = controller.callRefresh();
      await tester.pump();
      expect(refreshes, 1);
      expect(controller.headerState!.phase, PullRefreshPhase.processing);
      await tester.pumpWidget(const SizedBox());
      await task;
      expect(tester.takeException(), isNull);
    });
  });
}
