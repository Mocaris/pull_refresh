import 'dart:async';

import 'package:flutter/material.dart' show MaterialApp, Scaffold, SliverAppBar;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/indicator_support.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

class _ProcessingIndicator extends PullRefreshIndicator {
  const _ProcessingIndicator({super.onEnd})
    : super(
        style: PullRefreshStyle.follow,
        visibility: PullRefreshVisibility.processing,
      );

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) =>
      const Text('processing indicator');

  @override
  bool get keepVisibleDuringRetraction => true;
}

void main() {
  for (final header in [true, false]) {
    testWidgets(
      'processing visibility distinguishes cancellation from a none task: header=$header',
      (tester) async {
        final controller = PullRefreshController();
        addTearDown(controller.dispose);
        final end = Completer<void>();
        final indicator = _ProcessingIndicator(onEnd: (_) => end.future);
        await _mount(
          tester,
          PullRefresh(
            controller: controller,
            header: indicator,
            footer: indicator,
            onRefresh: () => PullRefreshResult.none,
            onLoad: () => PullRefreshResult.none,
            child: const SizedBox.expand(),
          ),
        );
        final gesture = await tester.startGesture(const Offset(400, 300));
        await gesture.moveBy(Offset(0, header ? 40 : -40));
        await tester.pump();
        expect(find.text('processing indicator'), findsNothing);
        await gesture.cancel();
        await tester.pump();
        expect(find.text('processing indicator'), findsNothing);
        await tester.pumpAndSettle();
        final task = header ? controller.callRefresh() : controller.callLoad();
        await tester.pumpAndSettle();
        expect(find.text('processing indicator'), findsOneWidget);
        end.complete();
        await tester.pump();
        expect(find.text('processing indicator'), findsOneWidget);
        await tester.pumpAndSettle();
        await task;
        expect(find.text('processing indicator'), findsNothing);
      },
    );
  }

  for (final header in [true, false]) {
    for (final result in PullRefreshResult.values) {
      testWidgets(
        'phase owns the lifecycle and task lock: header=$header $result',
        (tester) async {
          final controller = PullRefreshController();
          addTearDown(controller.dispose);
          final start = Completer<void>();
          final task = Completer<PullRefreshResult>();
          final end = Completer<void>();
          final phases = <PullRefreshPhase>[];
          var calls = 0;
          PullRefreshIndicatorState state() =>
              header ? controller.headerState! : controller.footerState!;
          controller.addListener(() => phases.add(state().phase));
          final expected = header && result == PullRefreshResult.noMore
              ? PullRefreshResult.failure
              : result;
          final indicator = TestHeader(
            builder: (_, state) => Text(state.label),
            style: PullRefreshStyle.follow,
            completeDuration: const Duration(milliseconds: 100),
            onStart: (state) {
              expectSync(state.phase, PullRefreshPhase.ready);
              expectSync(state.result, PullRefreshResult.none);
              return start.future;
            },
            onEnd: (state) {
              expectSync(state.phase, PullRefreshPhase.ending);
              expectSync(state.result, expected);
              expectSync(state.isPulling, isFalse);
              return end.future;
            },
          );
          Future<PullRefreshResult> run() {
            calls++;
            return task.future;
          }

          await _mount(
            tester,
            PullRefresh(
              controller: controller,
              header: indicator,
              footer: indicator,
              onRefresh: run,
              onLoad: run,
              child: const SizedBox.expand(),
            ),
          );
          expect(state().phase, PullRefreshPhase.idle);
          expect(state().result, PullRefreshResult.none);
          final running = header
              ? controller.callRefresh()
              : controller.callLoad();
          await tester.pumpAndSettle();
          expect(state().phase, PullRefreshPhase.ready);
          await controller.callRefresh();
          await controller.callLoad();
          expect(calls, 0);
          start.complete();
          await tester.pumpAndSettle();
          expect(state().phase, PullRefreshPhase.processing);
          expect(state().result, PullRefreshResult.none);
          expect(calls, 1);
          task.complete(result);
          await tester.pump();
          expect(state().phase, PullRefreshPhase.result);
          expect(state().result, expected);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pumpAndSettle();
          expect(state().phase, PullRefreshPhase.ending);
          await controller.callRefresh();
          await controller.callLoad();
          expect(calls, 1);
          end.complete();
          await tester.pumpAndSettle();
          await running;
          expect(
            phases,
            containsAllInOrder([
              PullRefreshPhase.ready,
              PullRefreshPhase.processing,
              PullRefreshPhase.result,
              PullRefreshPhase.ending,
              PullRefreshPhase.retracting,
              PullRefreshPhase.idle,
            ]),
          );
          expect(state().phase, PullRefreshPhase.idle);
          expect(
            state().result,
            !header && result == PullRefreshResult.noMore
                ? PullRefreshResult.noMore
                : PullRefreshResult.none,
          );
          controller.resetNoMore();
          await tester.pumpAndSettle();
          expect(controller.footerState!.result, PullRefreshResult.none);
          expect(controller.footerState!.noMore, isFalse);
        },
      );
    }
  }

  for (final kind in ['static', 'nested', 'horizontal']) {
    for (final header in [true, false]) {
      testWidgets(
        'cancel publishes retraction without a task: $kind header=$header',
        (tester) async {
          final controller = PullRefreshController();
          addTearDown(controller.dispose);
          var calls = 0;
          final horizontal = kind == 'horizontal';
          final refresh = PullRefresh(
            controller: controller,
            scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
            triggerDistance: 60,
            header: const PullClassicHeader(style: PullRefreshStyle.follow),
            footer: const PullClassicFooter(style: PullRefreshStyle.follow),
            onRefresh: () => calls++,
            onLoad: () => calls++,
            child: const SizedBox.expand(),
          );
          await _mount(
            tester,
            kind == 'nested'
                ? NestedScrollView(
                    headerSliverBuilder: (_, _) => [
                      const SliverAppBar(pinned: true),
                    ],
                    body: refresh,
                  )
                : refresh,
          );
          if (kind == 'nested' && !header) {
            final outer = tester
                .state<NestedScrollViewState>(find.byType(NestedScrollView))
                .outerController;
            outer.jumpTo(outer.position.maxScrollExtent);
            await tester.pumpAndSettle();
          }
          PullRefreshIndicatorState state() =>
              header ? controller.headerState! : controller.footerState!;
          final gesture = await tester.startGesture(const Offset(400, 300));
          final distance = header ? 40.0 : -40.0;
          await gesture.moveBy(
            horizontal ? Offset(distance, 0) : Offset(0, distance),
          );
          await tester.pump();
          expect(state().phase, PullRefreshPhase.drag);
          await gesture.cancel();
          await tester.pump();
          expect(state().phase, PullRefreshPhase.retracting);
          expect(state().result, PullRefreshResult.none);
          expect(state().visualOffset, greaterThan(0));
          await tester.pumpAndSettle();
          expect(state().phase, PullRefreshPhase.idle);
          expect(state().visualOffset, 0);
          expect(calls, 0);
        },
      );
    }
  }

  for (final horizontal in [true, false]) {
    for (final fromResult in [true, false]) {
      testWidgets(
        'noMore preserves gesture phases and reset result: horizontal=$horizontal result=$fromResult',
        (tester) async {
          final controller = PullRefreshController();
          addTearDown(controller.dispose);
          var calls = 0;
          await _mount(
            tester,
            PullRefresh(
              controller: controller,
              scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
              triggerDistance: 60,
              hasMore: fromResult,
              footer: const PullClassicFooter(style: PullRefreshStyle.follow),
              onLoad: () {
                calls++;
                return PullRefreshResult.noMore;
              },
              child: const SizedBox.expand(),
            ),
          );
          if (fromResult) {
            final task = controller.callLoad();
            await tester.pumpAndSettle();
            await task;
          }
          expect(controller.footerState!.phase, PullRefreshPhase.idle);
          expect(controller.footerState!.noMore, isTrue);
          final gesture = await tester.startGesture(const Offset(400, 300));
          await gesture.moveBy(
            horizontal ? const Offset(-40, 0) : const Offset(0, -40),
          );
          await tester.pump();
          expect(controller.footerState!.phase, PullRefreshPhase.drag);
          await gesture.moveBy(
            horizontal ? const Offset(-80, 0) : const Offset(0, -80),
          );
          await tester.pump();
          expect(controller.footerState!.phase, PullRefreshPhase.armed);
          expect(controller.footerState!.label, '没有更多数据');
          await gesture.up();
          await tester.pump();
          expect(controller.footerState!.phase, PullRefreshPhase.retracting);
          await tester.pumpAndSettle();
          expect(calls, fromResult ? 1 : 0);
          controller.resetNoMore();
          await tester.pumpAndSettle();
          expect(controller.footerState!.phase, PullRefreshPhase.idle);
          expect(controller.footerState!.result, PullRefreshResult.none);
          expect(controller.footerState!.noMore, !fromResult);
        },
      );
    }
  }
}
