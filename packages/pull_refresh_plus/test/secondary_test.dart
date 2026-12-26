import 'dart:async';

import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Widget _appearance(BuildContext context, PullRefreshIndicatorState state) =>
    Text(state.label);

PullRefreshSecondary _secondary({
  double triggerDistance = 160,
  double? extent = 300,
  double closeTriggerDistance = 70,
}) => PullRefreshSecondary(
  triggerDistance: triggerDistance,
  extent: extent,
  closeTriggerDistance: closeTriggerDistance,
  builder: (context, state) => ColoredBox(
    color: const Color(0xff224466),
    child: Center(child: Text('second ${state.phase.name}')),
  ),
);

const _panelKey = ValueKey('pull-refresh-secondary');

Future<TestGesture> _drag(WidgetTester tester, double dy) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  return gesture;
}

void main() {
  testWidgets(
    'release past secondary threshold opens panel instead of refresh',
    (tester) async {
      var refreshes = 0;
      await _mount(
        tester,
        PullRefresh(
          header: TestHeader(
            style: PullRefreshStyle.follow,
            builder: _appearance,
          ),
          secondaryHeader: _secondary(),
          onRefresh: () {
            refreshes++;
            return PullRefreshResult.success;
          },
          child: const SizedBox.expand(),
        ),
      );
      expect(find.byKey(_panelKey), findsNothing);
      final gesture = await _drag(tester, 150);
      expect(find.text('松开刷新'), findsOneWidget);
      expect(find.byKey(_panelKey), findsNothing);
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      expect(find.byKey(_panelKey), findsOneWidget);
      expect(find.text('second armed'), findsOneWidget);
      expect(find.text('松开刷新'), findsNothing);
      expect(tester.getSize(find.byKey(_panelKey)).height, lessThan(300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(refreshes, 0);
      expect(find.text('second open'), findsOneWidget);
      expect(tester.getSize(find.byKey(_panelKey)).height, 300);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('releasing between thresholds still refreshes normally', (
    tester,
  ) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefresh(
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        secondaryHeader: _secondary(),
        onRefresh: () {
          refreshes++;
          return PullRefreshResult.success;
        },
        child: const SizedBox.expand(),
      ),
    );
    final gesture = await _drag(tester, 140);
    expect(find.byKey(_panelKey), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(find.byKey(_panelKey), findsNothing);
  });

  testWidgets('dragging back below thresholds cancels secondary preview', (
    tester,
  ) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefresh(
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        secondaryHeader: _secondary(),
        onRefresh: () {
          refreshes++;
          return PullRefreshResult.success;
        },
        child: const SizedBox.expand(),
      ),
    );
    final gesture = await _drag(tester, 210);
    expect(find.text('second armed'), findsOneWidget);
    expect(find.byKey(_panelKey), findsOneWidget);
    await gesture.moveBy(const Offset(0, -150));
    await tester.pump();
    expect(find.byKey(_panelKey), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(refreshes, 0);
    expect(find.byKey(_panelKey), findsNothing);
    expect(find.text('下拉刷新'), findsNothing);
  });

  testWidgets('open panel retracts, closes past threshold and then refreshes', (
    tester,
  ) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefresh(
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        secondaryHeader: _secondary(),
        onRefresh: () {
          refreshes++;
          return PullRefreshResult.success;
        },
        child: const SizedBox.expand(),
      ),
    );
    final opening = await _drag(tester, 220);
    await opening.up();
    await tester.pumpAndSettle();
    expect(find.text('second open'), findsOneWidget);

    final closing = await tester.startGesture(const Offset(400, 200));
    await closing.moveBy(const Offset(0, -120));
    await tester.pump();
    expect(find.byKey(_panelKey), findsOneWidget);
    expect(tester.getSize(find.byKey(_panelKey)).height, lessThan(300));
    await closing.up();
    await tester.pumpAndSettle();
    expect(find.byKey(_panelKey), findsNothing);
    expect(refreshes, 0);

    final refresh = await _drag(tester, 150);
    await refresh.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(find.byKey(_panelKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small retraction springs back open', (tester) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        secondaryHeader: _secondary(),
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final open = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await open;
    expect(find.text('second open'), findsOneWidget);
    final drag = await tester.startGesture(const Offset(400, 200));
    await drag.moveBy(const Offset(0, -60));
    await tester.pump();
    final retracted = tester.getSize(find.byKey(_panelKey)).height;
    expect(retracted, inExclusiveRange(250, 300));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(_panelKey)).height, 300);
    expect(find.text('second open'), findsOneWidget);
  });

  testWidgets('controller opens and closes secondary; disabled calls no-op', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final plain = PullRefreshController();
    addTearDown(controller.dispose);
    addTearDown(plain.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        secondaryHeader: _secondary(extent: null),
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final viewport = tester.getSize(find.byType(PullRefresh)).height;
    final open = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await open;
    expect(find.text('second open'), findsOneWidget);
    expect(tester.getSize(find.byKey(_panelKey)).height, viewport);
    final close = controller.closeHeaderSecondary();
    await tester.pumpAndSettle();
    await close;
    expect(find.byKey(_panelKey), findsNothing);
    await controller.closeHeaderSecondary();
    await tester.pump();

    await _mount(
      tester,
      PullRefresh(
        controller: plain,
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final disabled = plain.openHeaderSecondary();
    await tester.pumpAndSettle();
    await disabled;
    expect(find.byKey(_panelKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('controller open is ignored while a task is busy', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    final pending = Completer<PullRefreshResult>();
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        secondaryHeader: _secondary(),
        onRefresh: () => pending.future,
        child: const SizedBox.expand(),
      ),
    );
    final refresh = controller.callRefresh();
    await tester.pumpAndSettle();
    final ignored = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await ignored;
    expect(find.byKey(_panelKey), findsNothing);
    pending.complete(PullRefreshResult.success);
    await tester.pumpAndSettle();
    await refresh;
    final opened = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await opened;
    expect(find.text('second open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('secondary uses subtree configuration and stays header-only', (
    tester,
  ) async {
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefreshConfiguration(
        header: TestHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        secondaryHeader: _secondary(),
        child: PullRefresh(
          onRefresh: () {
            refreshes++;
            return PullRefreshResult.success;
          },
          onLoad: () {
            loads++;
            return PullRefreshResult.success;
          },
          child: const SizedBox.expand(),
        ),
      ),
    );
    final opening = await _drag(tester, 220);
    await opening.up();
    await tester.pumpAndSettle();
    expect(find.text('second open'), findsOneWidget);
    expect(refreshes, 0);

    final closing = await tester.startGesture(const Offset(400, 200));
    await closing.moveBy(const Offset(0, -120));
    await closing.up();
    await tester.pumpAndSettle();
    expect(find.byKey(_panelKey), findsNothing);
    final load = await _drag(tester, -150);
    await load.up();
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(find.byKey(_panelKey), findsNothing);
  });

  testWidgets('secondary panel anchors to the header edge for each direction', (
    tester,
  ) async {
    for (final config in [
      (axis: Axis.vertical, reverse: false),
      (axis: Axis.vertical, reverse: true),
      (axis: Axis.horizontal, reverse: false),
      (axis: Axis.horizontal, reverse: true),
    ]) {
      final controller = PullRefreshController();
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          scrollDirection: config.axis,
          reverse: config.reverse,
          header: TestHeader(
            style: PullRefreshStyle.follow,
            builder: _appearance,
          ),
          secondaryHeader: _secondary(extent: 200),
          onRefresh: () => PullRefreshResult.success,
          child: const SizedBox.expand(),
        ),
      );
      final open = controller.openHeaderSecondary();
      await tester.pumpAndSettle();
      await open;
      final panel = tester.getRect(find.byKey(_panelKey));
      final box = tester.getRect(find.byType(PullRefresh));
      if (config.axis == Axis.vertical) {
        expect(panel.height, 200);
        expect(panel.top, config.reverse ? isNot(box.top) : box.top);
        expect(panel.bottom, config.reverse ? box.bottom : isNot(box.bottom));
      } else {
        expect(panel.width, 200);
        expect(panel.left, config.reverse ? isNot(box.left) : box.left);
        expect(panel.right, config.reverse ? box.right : isNot(box.right));
      }
      expect(tester.takeException(), isNull);
      controller.dispose();
      await _mount(tester, const SizedBox());
    }
  });
}
