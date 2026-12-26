import 'dart:async';

import 'package:flutter/material.dart' show MaterialApp, Scaffold, SliverAppBar;
import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Future<void> _pull(
  WidgetTester tester, {
  bool header = true,
  Axis axis = Axis.vertical,
}) async {
  final gesture = await tester.startGesture(const Offset(400, 250));
  final distance = header ? 150.0 : -150.0;
  await gesture.moveBy(
    axis == Axis.vertical ? Offset(0, distance) : Offset(distance, 0),
  );
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

PullRefreshIndicator _indicator({PullRefreshIndicatorCallback? onEnd}) =>
    PullRefreshIndicator(
      style: PullRefreshStyle.follow,
      completeDuration: const Duration(milliseconds: 100),
      onEnd: onEnd,
      builder: (_, state) => Text(state.label),
    );

void main() {
  test('indicator state defaults to no result independently of mode', () {
    const state = PullRefreshIndicatorState(
      isHeader: false,
      phase: PullRefreshPhase.idle,
      noMore: true,
      offset: 0,
      triggerDistance: 80,
    );
    expect(state.result, PullRefreshResult.none);
  });

  for (final position in [IndicatorPosition.above, IndicatorPosition.behind]) {
    for (final fromResult in [true, false]) {
      for (final style in PullRefreshStyle.values) {
        for (final visibility in PullRefreshVisibility.values) {
          testWidgets(
            'no-more footer follows visibility without loading: result=$fromResult $position $style $visibility',
            (tester) async {
              var loads = 0;
              var starts = 0;
              var ends = 0;
              PullRefreshIndicatorState? displayed;
              const footerKey = ValueKey('no-more footer');
              final alwaysVisible =
                  visibility == PullRefreshVisibility.always ||
                  visibility == PullRefreshVisibility.contentEmpty;
              await _mount(
                tester,
                PullRefresh(
                  hasMore: fromResult,
                  onLoad: () {
                    loads++;
                    return PullRefreshResult.noMore;
                  },
                  footer: PullRefreshFooter(
                    style: style,
                    position: position,
                    visibility: visibility,
                    onStart: (_) => starts++,
                    onEnd: (_) => ends++,
                    builder: (_, state) {
                      displayed = state;
                      return Text(state.label, key: footerKey);
                    },
                  ),
                  child: const SizedBox.expand(),
                ),
              );
              if (fromResult) await _pull(tester, header: false);
              final expectedCalls = fromResult ? 1 : 0;
              expect(loads, expectedCalls);
              expect(
                find.byKey(footerKey),
                alwaysVisible ? findsOneWidget : findsNothing,
              );
              final gesture = await tester.startGesture(const Offset(400, 250));
              await gesture.moveBy(const Offset(0, -150));
              await tester.pump(const Duration(milliseconds: 250));
              final visible =
                  visibility == PullRefreshVisibility.onDrag ||
                  alwaysVisible;
              expect(
                find.byKey(footerKey),
                visible ? findsOneWidget : findsNothing,
              );
              if (visible) {
                expect(displayed!.noMore, isTrue);
                expect(displayed!.phase, PullRefreshPhase.armed);
                expect(displayed!.offset, greaterThan(80));
                expect(displayed!.visualOffset, greaterThan(0));
              }
              final translation = tester
                  .widget<Transform>(
                    find.byKey(const ValueKey('pull-refresh-content')),
                  )
                  .transform
                  .storage[13];
              expect(
                translation,
                style == PullRefreshStyle.fixed ? isZero : lessThan(0),
              );
              await gesture.up();
              await tester.pumpAndSettle();
              expect(loads, expectedCalls);
              expect(starts, expectedCalls);
              expect(ends, expectedCalls);
              expect(
                find.byKey(footerKey),
                alwaysVisible ? findsOneWidget : findsNothing,
              );
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  }
  for (final nested in [false, true]) {
    testWidgets(
      'no-more footer waits for scroll-chain bottom: nested=$nested',
      (tester) async {
        final controller = ScrollController();
        final nestedKey = GlobalKey<NestedScrollViewState>();
        var loads = 0;
        final body = PullRefresh(
          hasMore: false,
          onLoad: () => loads++,
          footer: _indicator(),
          child: ListView.builder(
            controller: nested ? null : controller,
            itemCount: 80,
            itemExtent: 50,
            itemBuilder: (_, index) => Text('item $index'),
          ),
        );
        await _mount(
          tester,
          nested
              ? NestedScrollView(
                  key: nestedKey,
                  headerSliverBuilder: (_, _) => [
                    const SliverAppBar(pinned: true, expandedHeight: 180),
                  ],
                  body: body,
                )
              : body,
        );
        var gesture = await tester.startGesture(const Offset(400, 250));
        await gesture.moveBy(const Offset(0, -150));
        await tester.pump();
        expect(find.text('没有更多数据'), findsNothing);
        await gesture.up();
        await tester.pumpAndSettle();
        if (nested) {
          final state = nestedKey.currentState!;
          state.outerController.jumpTo(
            state.outerController.position.maxScrollExtent,
          );
          await tester.pump();
          state.innerController.jumpTo(
            state.innerController.position.maxScrollExtent,
          );
        } else {
          controller.jumpTo(controller.position.maxScrollExtent);
        }
        await tester.pumpAndSettle();
        gesture = await tester.startGesture(const Offset(400, 250));
        await gesture.moveBy(const Offset(0, -150));
        await tester.pump();
        expect(find.text('没有更多数据'), findsOneWidget);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.text('没有更多数据'), findsNothing);
        expect(loads, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );
  }

  for (final header in [true, false]) {
    for (final result in PullRefreshResult.values) {
      for (final asynchronous in [false, true]) {
        testWidgets(
          'explicit result reaches lifecycle: header=$header result=$result async=$asynchronous',
          (tester) async {
            final expected = header && result == PullRefreshResult.noMore
                ? PullRefreshResult.failure
                : result;
            PullRefreshResult? ended;
            final controller = PullRefreshController();
            addTearDown(controller.dispose);
            var calls = 0;
            Object run() {
              calls++;
              return asynchronous
                  ? Future<PullRefreshResult>.value(result)
                  : result;
            }

            final indicator = _indicator(
              onEnd: (state) {
                ended = state.result;
                expect(
                  state.result,
                  header && result == PullRefreshResult.noMore
                      ? PullRefreshResult.failure
                      : result,
                );
                expect(state.phase, PullRefreshPhase.ending);
              },
            );
            await _mount(
              tester,
              PullRefresh(
                controller: controller,
                header: indicator,
                footer: indicator,
                onRefresh: header ? run : null,
                onLoad: header ? null : run,
                child: const SizedBox.expand(),
              ),
            );
            expect(controller.headerState!.result, PullRefreshResult.none);
            expect(controller.footerState!.result, PullRefreshResult.none);
            await _pull(tester, header: header);
            expect(ended, expected);
            expect(calls, 1);
            expect(
              header
                  ? controller.headerState!.result
                  : controller.footerState!.result,
              !header && result == PullRefreshResult.noMore
                  ? PullRefreshResult.noMore
                  : PullRefreshResult.none,
            );
            expect(tester.takeException(), isNull);
            await _pull(tester, header: header);
            expect(
              calls,
              !header && result == PullRefreshResult.noMore ? 1 : 2,
            );
          },
        );
      }
    }
  }

  for (final asynchronous in [false, true]) {
    testWidgets('legacy void callbacks still succeed: $asynchronous', (
      tester,
    ) async {
      final ends = <PullRefreshResult>[];
      void syncRun() {}
      Future<void> asyncRun() async {}
      final indicator = _indicator(
        onEnd: (state) {
          ends.add(state.result);
          expect(state.result, PullRefreshResult.success);
        },
      );
      await _mount(
        tester,
        PullRefresh(
          header: indicator,
          footer: indicator,
          onRefresh: asynchronous ? asyncRun : syncRun,
          onLoad: asynchronous ? asyncRun : syncRun,
          child: const SizedBox.expand(),
        ),
      );
      await _pull(tester);
      await _pull(tester, header: false);
      expect(ends, [PullRefreshResult.success, PullRefreshResult.success]);
    });
  }

  for (final outcome in ['none', 'success', 'failure', 'noMore', 'throw']) {
    testWidgets('refresh outcome controls no-more recovery: $outcome', (
      tester,
    ) async {
      var loads = 0;
      final error = StateError('refresh failed');
      await _mount(
        tester,
        PullRefresh(
          header: _indicator(),
          footer: _indicator(),
          onRefresh: () {
            if (outcome == 'throw') throw error;
            return switch (outcome) {
              'none' => PullRefreshResult.none,
              'success' => PullRefreshResult.success,
              'noMore' => PullRefreshResult.noMore,
              _ => PullRefreshResult.failure,
            };
          },
          onLoad: () {
            loads++;
            return PullRefreshResult.noMore;
          },
          child: const SizedBox.expand(),
        ),
      );
      await _pull(tester, header: false);
      await _pull(tester, header: false);
      expect(loads, 1);
      await _pull(tester);
      expect(tester.takeException(), outcome == 'throw' ? same(error) : isNull);
      await _pull(tester, header: false);
      expect(loads, outcome == 'success' ? 2 : 1);
    });
  }

  testWidgets('legacy successful refresh also restores result-based loading', (
    tester,
  ) async {
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        header: _indicator(),
        footer: _indicator(),
        onRefresh: () async {},
        onLoad: () {
          loads++;
          return PullRefreshResult.noMore;
        },
        child: const SizedBox.expand(),
      ),
    );
    await _pull(tester, header: false);
    await _pull(tester);
    await _pull(tester, header: false);
    expect(loads, 2);
  });

  testWidgets('no-more survives parent rebuild and resets with hasMore', (
    tester,
  ) async {
    late StateSetter update;
    var hasMore = true;
    var loads = 0;
    await _mount(
      tester,
      StatefulBuilder(
        builder: (_, setState) {
          update = setState;
          return PullRefresh(
            hasMore: hasMore,
            footer: PullRefreshFooter(
              visibility: PullRefreshVisibility.always,
              builder: (_, state) => Text(state.label),
            ),
            onLoad: () {
              loads++;
              return PullRefreshResult.noMore;
            },
            child: const SizedBox.expand(),
          );
        },
      ),
    );
    await _pull(tester, header: false);
    expect(find.text('没有更多数据'), findsOneWidget);
    update(() {});
    await tester.pump();
    await _pull(tester, header: false);
    expect(loads, 1);
    expect(find.text('没有更多数据'), findsOneWidget);
    update(() => hasMore = false);
    await tester.pump();
    update(() => hasMore = true);
    await tester.pump();
    expect(find.text('上拉加载'), findsOneWidget);
    await _pull(tester, header: false);
    expect(loads, 2);
  });

  testWidgets('successful refresh respects external hasMore=false', (
    tester,
  ) async {
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        hasMore: false,
        header: _indicator(),
        footer: _indicator(),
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
    );
    await _pull(tester);
    await _pull(tester, header: false);
    expect(refreshes, 1);
    expect(loads, 0);
  });

  testWidgets('no-more task result survives a failing end animation', (
    tester,
  ) async {
    var loads = 0;
    final error = StateError('end animation failed');
    await _mount(
      tester,
      PullRefresh(
        onLoad: () {
          loads++;
          return PullRefreshResult.noMore;
        },
        footer: _indicator(onEnd: (_) => throw error),
        child: const SizedBox.expand(),
      ),
    );
    await _pull(tester, header: false);
    expect(tester.takeException(), same(error));
    await _pull(tester, header: false);
    expect(loads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('horizontal no-more also disables semantic loading', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        scrollDirection: Axis.horizontal,
        onLoad: () {
          loads++;
          return PullRefreshResult.noMore;
        },
        footer: _indicator(),
        child: const SizedBox.expand(),
      ),
    );
    tester.semantics.customAction(
      find.semantics.byAction(SemanticsAction.customAction),
      const CustomSemanticsAction(label: '加载更多'),
    );
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(
      tester
          .getSemantics(find.byType(PullRefresh))
          .getSemanticsData()
          .customSemanticsActionIds,
      isEmpty,
    );
    final gesture = await tester.startGesture(const Offset(400, 250));
    await gesture.moveBy(const Offset(-150, 0));
    await tester.pump();
    expect(find.text('没有更多数据'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('没有更多数据'), findsNothing);
    expect(loads, 1);
    semantics.dispose();
  });

  testWidgets('disposed task result does not change a new refresh container', (
    tester,
  ) async {
    final pending = Completer<PullRefreshResult>();
    await _mount(
      tester,
      PullRefresh(
        onLoad: () => pending.future,
        footer: _indicator(),
        child: const SizedBox.expand(),
      ),
    );
    await _pull(tester, header: false);
    await tester.pumpWidget(const SizedBox());
    pending.complete(PullRefreshResult.noMore);
    await tester.pump();
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        onLoad: () {
          loads++;
          return PullRefreshResult.success;
        },
        footer: _indicator(),
        child: const SizedBox.expand(),
      ),
    );
    await _pull(tester, header: false);
    expect(loads, 1);
    expect(tester.takeException(), isNull);
  });
}
