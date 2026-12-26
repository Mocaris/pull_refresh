import 'dart:async';

import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/indicator_layout.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Widget _appearance(BuildContext context, PullRefreshIndicatorState state) =>
    Text(state.label);

Future<TestGesture> _drag(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  await gesture.moveBy(Offset(0, distance));
  await tester.pump();
  return gesture;
}

void main() {
  testWidgets('header and footer max over offsets clamp independently', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        physics: const PullRefreshPhysics(
          dragFactor: 1,
          headerMaxOverOffset: 20,
          footerMaxOverOffset: 60,
        ),
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        footer: PullRefreshFooter(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        onRefresh: () => PullRefreshResult.success,
        onLoad: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final down = await _drag(tester, 150);
    expect(controller.headerState!.visualOffset, 20);
    expect(controller.footerState!.visualOffset, 0);
    expect(
      tester
          .widget<PullRefreshLayout>(find.byType(PullRefreshLayout))
          .contentOffset,
      20,
    );
    await down.cancel();
    await tester.pumpAndSettle();

    final up = await _drag(tester, -150);
    expect(controller.footerState!.visualOffset, 60);
    expect(controller.headerState!.visualOffset, 0);
    expect(
      tester
          .widget<PullRefreshLayout>(find.byType(PullRefreshLayout))
          .contentOffset,
      60,
    );
    await up.cancel();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('unspecified edge falls back to maxOverOffset', (tester) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        physics: const PullRefreshPhysics(
          dragFactor: 1,
          maxOverOffset: 40,
          footerMaxOverOffset: 10,
        ),
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        footer: PullRefreshFooter(
          style: PullRefreshStyle.follow,
          builder: _appearance,
        ),
        onRefresh: () => PullRefreshResult.success,
        onLoad: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final down = await _drag(tester, 150);
    expect(controller.headerState!.visualOffset, 40);
    await down.cancel();
    await tester.pumpAndSettle();
    final up = await _drag(tester, -150);
    expect(controller.footerState!.visualOffset, 10);
    await up.cancel();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final isHeader in [true, false]) {
    testWidgets('per-edge cap limits held task content: header=$isHeader', (
      tester,
    ) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      final pending = Completer<PullRefreshResult>();
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          physics: const PullRefreshPhysics(
            maxOverOffset: 90,
            headerMaxOverOffset: 25,
            footerMaxOverOffset: 45,
          ),
          header: PullRefreshHeader(
            style: PullRefreshStyle.follow,
            builder: _appearance,
          ),
          footer: PullRefreshFooter(
            style: PullRefreshStyle.follow,
            builder: _appearance,
          ),
          onRefresh: () => pending.future,
          onLoad: () => pending.future,
          child: const SizedBox.expand(),
        ),
      );
      final task = isHeader
          ? controller.callRefresh()
          : controller.callLoad();
      await tester.pumpAndSettle();
      final expected = isHeader ? 25.0 : 45.0;
      final state = isHeader
          ? controller.headerState!
          : controller.footerState!;
      expect(state.visualOffset, expected);
      expect(
        tester
            .widget<PullRefreshLayout>(find.byType(PullRefreshLayout))
            .contentOffset,
        expected,
      );
      pending.complete(PullRefreshResult.success);
      await tester.pumpAndSettle();
      await task;
      expect(
        isHeader
            ? controller.headerState!.visualOffset
            : controller.footerState!.visualOffset,
        0,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
