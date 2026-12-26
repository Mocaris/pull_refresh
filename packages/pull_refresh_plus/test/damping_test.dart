import 'dart:async';

import 'package:flutter/material.dart'
    show Colors, MaterialApp, Scaffold, SliverAppBar;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

const _bodyKey = ValueKey('damped body');
const _indicatorKey = ValueKey('damped indicator');

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Widget _indicator(BuildContext context, PullRefreshIndicatorState state) =>
    SizedBox.expand(
      key: _indicatorKey,
      child: Center(child: Text(state.label)),
    );

Widget _content(String kind) => switch (kind) {
  'list' => ListView.builder(
    physics: const ClampingScrollPhysics(),
    itemExtent: 50,
    itemCount: 80,
    itemBuilder: (_, i) => Text('item $i'),
  ),
  'grid' => GridView.builder(
    physics: const ClampingScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      mainAxisExtent: 50,
    ),
    itemCount: 80,
    itemBuilder: (_, i) => Text('item $i'),
  ),
  'single' => const SingleChildScrollView(
    physics: ClampingScrollPhysics(),
    child: SizedBox(width: double.infinity, height: 4000),
  ),
  _ => const Center(child: Text('static')),
};

void main() {
  for (final kind in ['static', 'list', 'grid', 'single', 'nested']) {
    for (final isHeader in [true, false]) {
      testWidgets('increasing resistance: $kind header=$isHeader', (
        tester,
      ) async {
        PullRefreshIndicatorState? state;
        var calls = 0;
        final indicator = PullRefreshIndicator(
          style: PullRefreshStyle.follow,
          position: IndicatorPosition.behind,
          builder: (context, value) {
            state = value;
            return _indicator(context, value);
          },
        );
        final refresh = PullRefresh(
          onRefresh: isHeader
              ? () async {
                  calls++;
                }
              : null,
          onLoad: isHeader
              ? null
              : () async {
                  calls++;
                },
          header: isHeader ? indicator : const PullRefreshIndicator(),
          footer: isHeader ? const PullRefreshIndicator() : indicator,
          child: ColoredBox(
            key: _bodyKey,
            color: Colors.white,
            child: _content(kind),
          ),
        );
        final nestedKey = GlobalKey<NestedScrollViewState>();
        await _mount(
          tester,
          kind == 'nested'
              ? NestedScrollView(
                  key: nestedKey,
                  headerSliverBuilder: (_, _) => [
                    const SliverAppBar(expandedHeight: 200, pinned: true),
                  ],
                  body: refresh,
                )
              : refresh,
        );
        if (!isHeader) {
          if (kind == 'nested') {
            final outer = nestedKey.currentState!.outerController;
            outer.jumpTo(outer.position.maxScrollExtent);
          } else if (kind != 'static') {
            final position = tester
                .state<ScrollableState>(find.byType(Scrollable))
                .position;
            position.jumpTo(position.maxScrollExtent);
          }
          await tester.pump();
        }
        final original = tester.getRect(find.byKey(_bodyKey));
        final gesture = await tester.startGesture(const Offset(400, 300));
        final distances = <double>[];
        for (var i = 0; i < 3; i++) {
          await gesture.moveBy(Offset(0, isHeader ? 100 : -100));
          await tester.pump();
          distances.add(state!.visualOffset);
          expect(state!.visualOffset, greaterThan(0));
          expect(state!.visualOffset, lessThan(state!.offset));
          expect(tester.getRect(find.byKey(_indicatorKey)).height, 56);
          expect(
            tester.getRect(find.byKey(_bodyKey)).top - original.top,
            closeTo((isHeader ? 1 : -1) * state!.visualOffset, .001),
          );
        }
        expect(distances[1], greaterThan(distances[0]));
        expect(distances[2], greaterThan(distances[1]));
        expect(
          distances[2] - distances[1],
          lessThan(distances[1] - distances[0]),
        );
        expect(state!.offset, greaterThan(160));
        expect(state!.phase, PullRefreshPhase.armed);
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(find.byKey(_indicatorKey), findsNothing);
        expect(tester.getRect(find.byKey(_bodyKey)), original);
      });
    }
  }

  for (final isHeader in [true, false]) {
    testWidgets(
      'release settles to task extent and completion retracts: header=$isHeader',
      (tester) async {
        final task = Completer<void>();
        PullRefreshIndicatorState? state;
        var calls = 0;
        Future<void> run() {
          calls++;
          return task.future;
        }

        final indicator = PullRefreshIndicator(
          style: PullRefreshStyle.follow,
          position: IndicatorPosition.behind,
          builder: (context, value) {
            state = value;
            return _indicator(context, value);
          },
        );
        await _mount(
          tester,
          PullRefresh(
            onRefresh: isHeader ? run : null,
            onLoad: isHeader ? null : run,
            header: isHeader ? indicator : const PullRefreshIndicator(),
            footer: isHeader ? const PullRefreshIndicator() : indicator,
            child: const Center(child: Text('static')),
          ),
        );
        final gesture = await tester.startGesture(const Offset(400, 300));
        await gesture.moveBy(Offset(0, isHeader ? 100 : -100));
        await tester.pump();
        expect(state!.phase, PullRefreshPhase.armed);
        expect(state!.visualOffset, lessThan(56));
        final pulled = state!.visualOffset;
        await gesture.up();
        await tester.pump();
        expect(calls, 1);
        expect(state!.phase, PullRefreshPhase.processing);
        expect(state!.visualOffset, closeTo(pulled, .001));
        await tester.pump(const Duration(milliseconds: 100));
        expect(state!.visualOffset, greaterThan(pulled));
        expect(state!.visualOffset, lessThan(56));
        await tester.pumpAndSettle();
        expect(state!.visualOffset, 56);
        task.complete();
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(state!.visualOffset, 56);
        await tester.pump(const Duration(milliseconds: 100));
        expect(state!.visualOffset, inExclusiveRange(0, 56));
        await tester.pumpAndSettle();
        expect(find.byKey(_indicatorKey), findsNothing);
        expect(calls, 1);
      },
    );
  }

  testWidgets('same distance gives the same resistance across event sizes', (
    tester,
  ) async {
    PullRefreshIndicatorState? state;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {},
        header: PullRefreshIndicator(
          style: PullRefreshStyle.follow,
          position: IndicatorPosition.behind,
          builder: (context, value) {
            state = value;
            return _indicator(context, value);
          },
        ),
        child: const Center(child: Text('static')),
      ),
    );
    final first = await tester.startGesture(const Offset(400, 300));
    await first.moveBy(const Offset(0, 70));
    await tester.pump();
    final distance = state!.visualOffset;
    await first.cancel();
    await tester.pumpAndSettle();
    final second = await tester.startGesture(const Offset(400, 300));
    await second.moveBy(const Offset(0, 40));
    await tester.pump();
    await second.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(state!.visualOffset, closeTo(distance, .001));
    await second.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'interrupting a return preserves position and does not inherit arming',
    (tester) async {
      PullRefreshIndicatorState? state;
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () async {
            calls++;
          },
          header: PullRefreshIndicator(
            style: PullRefreshStyle.follow,
            position: IndicatorPosition.behind,
            builder: (context, value) {
              state = value;
              return _indicator(context, value);
            },
          ),
          child: const Center(child: Text('static')),
        ),
      );
      final first = await tester.startGesture(const Offset(400, 300));
      await first.moveBy(const Offset(0, 70));
      await tester.pump();
      final pulled = state!.visualOffset;
      await first.up();
      await tester.pump();
      expect(state!.visualOffset, pulled);
      await tester.pump(const Duration(milliseconds: 100));
      final returning = state!.visualOffset;
      expect(returning, inExclusiveRange(0, pulled));
      final second = await tester.startGesture(const Offset(400, 300));
      await tester.pump();
      expect(state!.visualOffset, closeTo(returning, .001));
      await second.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(state!.visualOffset, greaterThan(returning));
      expect(state!.offset, 12);
      expect(state!.phase, PullRefreshPhase.drag);
      await second.up();
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.byKey(_indicatorKey), findsNothing);
    },
  );

  testWidgets('reduced motion skips release animations', (tester) async {
    final task = Completer<void>();
    PullRefreshIndicatorState? state;
    await _mount(
      tester,
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: PullRefresh(
          onRefresh: () => task.future,
          header: PullRefreshIndicator(
            style: PullRefreshStyle.follow,
            position: IndicatorPosition.behind,
            builder: (context, value) {
              state = value;
              return _indicator(context, value);
            },
          ),
          child: const Center(child: Text('static')),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(0, 100));
    await gesture.up();
    await tester.pump();
    expect(state!.visualOffset, 56);
    task.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_indicatorKey), findsNothing);
  });
}
