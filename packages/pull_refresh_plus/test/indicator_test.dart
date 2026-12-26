import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart'
    show Colors, MaterialApp, Scaffold, SliverAppBar;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/indicator_layout.dart';
import 'package:pull_refresh_plus/src/indicator/styles/indicator_styles.dart';

const _indicatorKey = ValueKey('custom indicator');
const _bodyKey = ValueKey('body');

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Future<TestGesture> _drag(WidgetTester tester, double dy) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  return gesture;
}

Widget _indicator(BuildContext context, PullRefreshIndicatorState state) =>
    ColoredBox(
      key: _indicatorKey,
      color: Colors.blue,
      child: Center(child: Text(state.label)),
    );

void _expectNoFade() {
  final layout = find.byType(PullRefreshLayout);
  for (final type in [
    AnimatedOpacity,
    FadeTransition,
    Opacity,
    AnimatedSwitcher,
  ]) {
    expect(
      find.descendant(of: layout, matching: find.byType(type)),
      findsNothing,
    );
  }
}

void main() {
  for (final isHeader in [true, false]) {
    for (final style in [PullRefreshStyle.follow, PullRefreshStyle.unFollow]) {
      for (final failed in [false, true]) {
        testWidgets(
          'completion remains during return: header=$isHeader $style failed=$failed',
          (tester) async {
            final task = Completer<void>();
            var calls = 0;
            PullRefreshIndicatorState? state;
            Future<void> run() {
              calls++;
              return task.future;
            }

            final indicator = PullRefreshIndicator(
              style: style,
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
                child: const SizedBox.expand(
                  child: ColoredBox(color: Colors.white),
                ),
              ),
            );
            final gesture = await _drag(tester, isHeader ? 150 : -150);
            await gesture.up();
            await tester.pumpAndSettle();
            final held = tester.getRect(find.byKey(_indicatorKey));
            final error = StateError('refresh failed');
            if (failed) {
              task.completeError(error);
            } else {
              task.complete();
            }
            await tester.pump();
            await tester.pump();
            await tester.pump();
            if (failed) expect(tester.takeException(), same(error));
            final mode = failed
                ? PullRefreshResult.failure
                : PullRefreshResult.success;
            expect(state!.result, mode);
            expect(tester.getRect(find.byKey(_indicatorKey)), held);
            await tester.pump(const Duration(milliseconds: 100));
            expect(state!.visualOffset, inExclusiveRange(0, 56));
            expect(state!.result, mode);
            final next = await _drag(
              tester,
              isHeader ? kTouchSlop + 20 : -kTouchSlop - 20,
            );
            expect(state!.phase, PullRefreshPhase.drag);
            await next.up();
            await tester.pumpAndSettle();
            expect(calls, 1);
            expect(find.byKey(_indicatorKey), findsNothing);
          },
        );
      }
    }
  }

  for (final isHeader in [true, false]) {
    testWidgets('behind is uncovered before following: header=$isHeader', (
      tester,
    ) async {
      const indicator = PullRefreshIndicator(
        extent: 64,
        style: PullRefreshStyle.follow,
        position: IndicatorPosition.behind,
        builder: _indicator,
      );
      final layout = indicatorStyleLayout(PullRefreshStyle.follow);
      Future<void> render(double offset) {
        IndicatorPresentation presentation(bool header) => (
          indicator: indicator,
          state: PullRefreshIndicatorState(
            isHeader: header,
            phase: PullRefreshPhase.drag,
            offset: offset,
            triggerDistance: 80,
          ),
          layout: layout,
          geometry: layout.geometry(offset, 64),
          behindContent: true,
          visible: header == isHeader,
        );
        return _mount(
          tester,
          PullRefreshLayout(
            header: presentation(true),
            footer: presentation(false),
            pullDown: isHeader,
            contentOffset: offset,
            nativeOverscroll: 0,
            child: const SizedBox.expand(
              child: ColoredBox(key: _bodyKey, color: Colors.white),
            ),
          ),
        );
      }

      for (final frame in [
        (offset: 0.0, position: 0.0),
        (offset: 16.0, position: 0.0),
        (offset: 63.99, position: 0.0),
        (offset: 64.0, position: 0.0),
        (offset: 64.01, position: .01),
        (offset: 96.0, position: 32.0),
        (offset: 64.0, position: 0.0),
        (offset: 32.0, position: 0.0),
        (offset: 0.0, position: 0.0),
      ]) {
        await render(frame.offset);
        final rect = tester.getRect(find.byKey(_indicatorKey));
        final body = tester.getRect(find.byKey(_bodyKey));
        final viewport = tester.getRect(find.byType(PullRefreshLayout));
        expect(rect.height, 64);
        expect(
          isHeader ? rect.top - viewport.top : viewport.bottom - rect.bottom,
          closeTo(frame.position, .001),
        );
        if (frame.offset < 64) {
          expect(rect.intersect(body).height, closeTo(64 - frame.offset, .001));
        } else {
          expect(rect.overlaps(body), isFalse);
          expect(
            isHeader ? rect.bottom : rect.top,
            isHeader ? body.top : body.bottom,
          );
        }
        final stack = tester.widget<Stack>(
          find
              .descendant(
                of: find.byType(PullRefreshLayout),
                matching: find.byType(Stack),
              )
              .first,
        );
        expect(stack.children.first, isA<Positioned>());
        expect(stack.children.last, isA<Transform>());
      }
    });
  }

  for (final isHeader in [true, false]) {
    for (final disableAnimations in [false, true]) {
      testWidgets(
        'fixed shows and hides without fading or moving content: header=$isHeader disabled=$disableAnimations',
        (tester) async {
          final task = Completer<void>();
          var calls = 0;
          Future<void> run() {
            calls++;
            return task.future;
          }

          await _mount(
            tester,
            MediaQuery(
              data: MediaQueryData(disableAnimations: disableAnimations),
              child: PullRefresh(
                onRefresh: isHeader ? run : null,
                onLoad: isHeader ? null : run,
                header: const PullRefreshIndicator(builder: _indicator),
                footer: const PullRefreshIndicator(builder: _indicator),
                child: const SizedBox.expand(
                  child: ColoredBox(key: _bodyKey, color: Colors.white),
                ),
              ),
            ),
          );
          final original = tester.getRect(find.byKey(_bodyKey));
          final gesture = await _drag(tester, isHeader ? 150 : -150);
          final indicatorRect = tester.getRect(find.byKey(_indicatorKey));
          _expectNoFade();
          await gesture.moveBy(Offset(0, isHeader ? -100 : 100));
          await tester.pump();
          expect(find.text(isHeader ? '下拉刷新' : '上拉加载'), findsOneWidget);
          expect(tester.getRect(find.byKey(_indicatorKey)), indicatorRect);
          _expectNoFade();
          await gesture.moveBy(Offset(0, isHeader ? 100 : -100));
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
          expect(calls, 1);
          expect(tester.getRect(find.byKey(_indicatorKey)), indicatorRect);
          _expectNoFade();
          task.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump();
          expect(find.byKey(_indicatorKey), findsNothing);
          _expectNoFade();
          await tester.pumpAndSettle();
          for (final cancel in [false, true]) {
            final short = await _drag(
              tester,
              isHeader ? kTouchSlop + 20 : -kTouchSlop - 20,
            );
            expect(find.byKey(_indicatorKey), findsOneWidget);
            _expectNoFade();
            if (cancel) {
              await short.cancel();
            } else {
              await short.up();
            }
            await tester.pump();
            expect(find.byKey(_indicatorKey), findsNothing);
            _expectNoFade();
            await tester.pumpAndSettle();
          }
          expect(calls, 1);
          expect(tester.getRect(find.byKey(_bodyKey)), original);
        },
      );
    }
  }

  for (final isHeader in [true, false]) {
    for (final triggerDistance in [80.0, 120.0]) {
      testWidgets(
        'fixed appears as soon as dragging starts: header=$isHeader threshold=$triggerDistance',
        (tester) async {
          final task = Completer<void>();
          var calls = 0;
          Future<void> run() {
            calls++;
            return task.future;
          }

          const indicator = PullRefreshIndicator(builder: _indicator);
          await _mount(
            tester,
            PullRefresh(
              triggerDistance: triggerDistance,
              onRefresh: isHeader ? run : null,
              onLoad: isHeader ? null : run,
              header: isHeader ? indicator : const PullRefreshIndicator(),
              footer: isHeader ? const PullRefreshIndicator() : indicator,
              child: const SizedBox.expand(
                child: ColoredBox(key: _bodyKey, color: Colors.white),
              ),
            ),
          );
          final original = tester.getRect(find.byKey(_bodyKey));
          final viewport = tester.getRect(find.byType(PullRefresh));
          final gesture = await tester.startGesture(const Offset(400, 300));
          Future<void> move(double distance) async {
            await gesture.moveBy(Offset(0, isHeader ? distance : -distance));
            await tester.pump();
            expect(tester.getRect(find.byKey(_bodyKey)), original);
            expect(calls, 0);
          }

          expect(find.byKey(_indicatorKey), findsNothing);
          await move(kTouchSlop);
          expect(find.byKey(_indicatorKey), findsNothing);
          await move(1);
          expect(find.byKey(_indicatorKey), findsOneWidget);
          _expectNoFade();
          await tester.pump(const Duration(milliseconds: 180));
          expect(find.byKey(_indicatorKey), findsOneWidget);
          _expectNoFade();
          await move(triggerDistance / 2 - 1);
          _expectNoFade();
          await move(triggerDistance / 2 - 1);
          _expectNoFade();
          expect(find.text(isHeader ? '松开刷新' : '松开加载'), findsNothing);
          await move(1);
          _expectNoFade();
          expect(find.text(isHeader ? '松开刷新' : '松开加载'), findsOneWidget);
          final revealed = tester.getRect(find.byKey(_indicatorKey));
          expect(
            isHeader ? revealed.top : revealed.bottom,
            isHeader ? viewport.top : viewport.bottom,
          );
          await move(20);
          expect(tester.getRect(find.byKey(_indicatorKey)), revealed);
          await move(-21);
          _expectNoFade();
          expect(find.text(isHeader ? '松开刷新' : '松开加载'), findsNothing);
          await move(1);
          _expectNoFade();
          expect(tester.getRect(find.byKey(_indicatorKey)), revealed);
          await gesture.up();
          await tester.pumpAndSettle();
          expect(calls, 1);
          expect(tester.getRect(find.byKey(_indicatorKey)), revealed);
          expect(tester.getRect(find.byKey(_bodyKey)), original);
          task.complete();
          await tester.pumpAndSettle();
          expect(find.byKey(_indicatorKey), findsNothing);
          expect(tester.getRect(find.byKey(_bodyKey)), original);
        },
      );
    }
  }

  for (final isHeader in [true, false]) {
    for (final style in PullRefreshStyle.values) {
      testWidgets('style contract: header=$isHeader $style', (tester) async {
        final task = Completer<void>();
        var calls = 0;
        Future<void> run() {
          calls++;
          return task.future;
        }

        final indicator = PullRefreshIndicator(
          style: style,
          builder: _indicator,
        );
        await _mount(
          tester,
          PullRefresh(
            onRefresh: isHeader ? run : null,
            onLoad: isHeader ? null : run,
            header: isHeader ? indicator : const PullRefreshIndicator(),
            footer: isHeader ? const PullRefreshIndicator() : indicator,
            child: const SizedBox.expand(
              child: ColoredBox(key: _bodyKey, color: Colors.white),
            ),
          ),
        );
        final original = tester.getRect(find.byKey(_bodyKey));
        final viewport = tester.getRect(find.byType(PullRefresh));
        final gesture = await tester.startGesture(const Offset(400, 300));
        var previousContentOffset = 0.0;
        for (final distance in [50.0, 150.0, 150.0]) {
          await gesture.moveBy(Offset(0, isHeader ? distance : -distance));
          await tester.pump();
          final content = tester.getRect(find.byKey(_bodyKey));
          final contentOffset = (content.top - original.top).abs();
          if (style == PullRefreshStyle.fixed) {
            expect(content, original);
            expect(find.byKey(_indicatorKey), findsOneWidget);
          } else {
            expect(contentOffset, greaterThan(previousContentOffset));
            final rect = tester.getRect(find.byKey(_indicatorKey));
            final position = isHeader
                ? rect.top - viewport.top
                : viewport.bottom - rect.bottom;
            expect(rect.height, 56);
            if (style == PullRefreshStyle.unFollow) {
              expect(position, closeTo(math.min(0, contentOffset - 56), .001));
              if (contentOffset >= 56) expect(position, 0);
            } else {
              expect(position, closeTo(contentOffset - 56, .001));
              expect(
                isHeader ? rect.bottom : rect.top,
                isHeader ? content.top : content.bottom,
              );
            }
            final stack = tester.widget<Stack>(
              find
                  .descendant(
                    of: find.byType(PullRefreshLayout),
                    matching: find.byType(Stack),
                  )
                  .first,
            );
            expect(stack.children.first, isA<Transform>());
          }
          _expectNoFade();
          previousContentOffset = contentOffset;
          expect(calls, 0);
        }
        await gesture.up();
        await tester.pumpAndSettle();
        expect(calls, 1);
        _expectNoFade();
        expect(find.byKey(_indicatorKey), findsOneWidget);
        if (style == PullRefreshStyle.fixed) {
          expect(tester.getRect(find.byKey(_bodyKey)), original);
        }
        task.complete();
        await tester.pump();
        await tester.pump();
        await tester.pump();
        if (style == PullRefreshStyle.fixed) {
          expect(find.byKey(_indicatorKey), findsNothing);
          expect(tester.getRect(find.byKey(_bodyKey)), original);
        }
        _expectNoFade();
        await tester.pumpAndSettle();
        _expectNoFade();
        expect(find.byKey(_indicatorKey), findsNothing);
        expect(tester.getRect(find.byKey(_bodyKey)), original);
      });
    }
  }

  for (final isHeader in [true, false]) {
    for (final position in [
      IndicatorPosition.above,
      IndicatorPosition.behind,
    ]) {
      testWidgets(
        'style changes preserve scrollable: header=$isHeader $position',
        (tester) async {
          final task = Completer<void>();
          final indicator = PullRefreshIndicator(
            style: PullRefreshStyle.follow,
            processingStyle: PullRefreshStyle.unFollow,
            position: position,
            builder: _indicator,
          );
          await _mount(
            tester,
            PullRefresh(
              onRefresh: isHeader ? () => task.future : null,
              onLoad: isHeader ? null : () => task.future,
              header: isHeader ? indicator : const PullRefreshIndicator(),
              footer: isHeader ? const PullRefreshIndicator() : indicator,
              child: ListView.builder(
                itemExtent: 50,
                itemCount: 80,
                itemBuilder: (_, i) => Text('item $i'),
              ),
            ),
          );
          final original = tester.state<ScrollableState>(
            find.byType(Scrollable),
          );
          if (!isHeader) {
            original.position.jumpTo(original.position.maxScrollExtent);
            await tester.pumpAndSettle();
          }
          final gesture = await _drag(tester, isHeader ? 300 : -300);
          await gesture.up();
          await tester.pump();
          expect(
            tester.state<ScrollableState>(find.byType(Scrollable)),
            same(original),
          );
          await tester.pumpAndSettle();
          expect(
            tester.state<ScrollableState>(find.byType(Scrollable)),
            same(original),
          );
          task.complete();
          await tester.pumpAndSettle();
          expect(
            tester.state<ScrollableState>(find.byType(Scrollable)),
            same(original),
          );
        },
      );
    }
  }

  for (final isHeader in [true, false]) {
    for (final style in PullRefreshStyle.values) {
      for (final persistent in [true, false]) {
        testWidgets(
          'return remains continuous: header=$isHeader $style persistent=$persistent',
          (tester) async {
            final task = Completer<void>();
            final indicator = PullRefreshIndicator(
              style: style,
              processingStyle: style == PullRefreshStyle.fixed
                  ? PullRefreshStyle.follow
                  : PullRefreshStyle.fixed,
              visibility: persistent
                  ? PullRefreshVisibility.always
                  : PullRefreshVisibility.onDrag,
              builder: _indicator,
            );
            await _mount(
              tester,
              PullRefresh(
                onRefresh: isHeader ? () => task.future : null,
                onLoad: isHeader ? null : () => task.future,
                header: isHeader ? indicator : const PullRefreshIndicator(),
                footer: isHeader ? const PullRefreshIndicator() : indicator,
                child: const SizedBox.expand(
                  child: ColoredBox(color: Colors.white),
                ),
              ),
            );
            final gesture = await _drag(tester, isHeader ? 300 : -300);
            await gesture.up();
            await tester.pumpAndSettle();
            task.complete();
            await tester.pump();
            await tester.pump();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 100));
            if (!persistent) {
              await tester.pumpAndSettle();
              if (style == PullRefreshStyle.fixed) {
                final next = await tester.startGesture(const Offset(400, 300));
                await tester.pump();
                expect(find.byKey(_indicatorKey), findsNothing);
                await next.cancel();
              } else {
                expect(find.byKey(_indicatorKey), findsNothing);
              }
              await tester.pumpAndSettle();
              expect(find.byKey(_indicatorKey), findsNothing);
            } else {
              var previous = tester.getRect(find.byKey(_indicatorKey));
              for (
                var frame = 0;
                frame < 180 && tester.binding.hasScheduledFrame;
                frame++
              ) {
                await tester.pump(const Duration(milliseconds: 16));
                final current = tester.getRect(find.byKey(_indicatorKey));
                expect((current.top - previous.top).abs(), lessThan(12));
                expect((current.height - previous.height).abs(), lessThan(12));
                previous = current;
              }
              expect(tester.binding.hasScheduledFrame, isFalse);
              final viewport = tester.getRect(find.byType(PullRefresh));
              expect(previous.height, 56);
              expect(
                isHeader ? previous.top : previous.bottom,
                isHeader ? viewport.top : viewport.bottom,
              );
              final next = await tester.startGesture(const Offset(400, 300));
              await tester.pump();
              expect(tester.getRect(find.byKey(_indicatorKey)), previous);
              await next.cancel();
              await tester.pump();
              expect(tester.getRect(find.byKey(_indicatorKey)), previous);
              await tester.pump(const Duration(milliseconds: 100));
              expect(tester.getRect(find.byKey(_indicatorKey)), previous);
              await tester.pumpAndSettle();
            }
          },
        );
      }
    }
  }

  for (final isHeader in [true, false]) {
    for (final style in PullRefreshStyle.values) {
      for (final processingStyle in PullRefreshStyle.values) {
        testWidgets(
          'indicator geometry stays continuous: header=$isHeader $style to $processingStyle',
          (tester) async {
            final task = Completer<void>();
            final indicator = PullRefreshIndicator(
              style: style,
              processingStyle: processingStyle,
              builder: _indicator,
            );
            await _mount(
              tester,
              PullRefresh(
                onRefresh: isHeader ? () => task.future : null,
                onLoad: isHeader ? null : () => task.future,
                header: isHeader ? indicator : const PullRefreshIndicator(),
                footer: isHeader ? const PullRefreshIndicator() : indicator,
                child: const SizedBox.expand(
                  child: ColoredBox(color: Colors.white),
                ),
              ),
            );
            final gesture = await _drag(tester, isHeader ? 300 : -300);
            final pulled = tester.getRect(find.byKey(_indicatorKey));
            await gesture.up();
            await tester.pump();
            expect(tester.getRect(find.byKey(_indicatorKey)), pulled);
            await tester.pumpAndSettle();
            final held = tester.getRect(find.byKey(_indicatorKey));
            final viewport = tester.getRect(find.byType(PullRefresh));
            expect(held.height, 56);
            expect(
              isHeader ? held.top : held.bottom,
              isHeader ? viewport.top : viewport.bottom,
            );
            task.complete();
            await tester.pump();
            await tester.pump();
            await tester.pump();
            _expectNoFade();
            if (processingStyle == PullRefreshStyle.fixed) {
              expect(find.byKey(_indicatorKey), findsNothing);
              await tester.pumpAndSettle();
              expect(find.byKey(_indicatorKey), findsNothing);
              await tester.pumpAndSettle();
              return;
            }
            expect(tester.getRect(find.byKey(_indicatorKey)), held);
            var previous = held;
            for (
              var frame = 0;
              frame < 180 && find.byKey(_indicatorKey).evaluate().isNotEmpty;
              frame++
            ) {
              await tester.pump(const Duration(milliseconds: 16));
              if (find.byKey(_indicatorKey).evaluate().isEmpty) break;
              final current = tester.getRect(find.byKey(_indicatorKey));
              final edge = isHeader
                  ? current.top
                  : viewport.bottom - current.bottom;
              final previousEdge = isHeader
                  ? previous.top
                  : viewport.bottom - previous.bottom;
              expect(edge, lessThanOrEqualTo(previousEdge + .001));
              expect(current.height, lessThanOrEqualTo(previous.height + .001));
              previous = current;
            }
            expect(find.byKey(_indicatorKey), findsNothing);
            await tester.pumpAndSettle();
          },
        );
      }
    }
  }

  for (final isHeader in [true, false]) {
    for (final style in PullRefreshStyle.values) {
      testWidgets('zero-offset frame does not flash: header=$isHeader $style', (
        tester,
      ) async {
        final indicator = PullRefreshIndicator(
          style: style,
          builder: _indicator,
        );
        Future<void> render(double offset) => _mount(
          tester,
          PullRefreshLayout(
            header: (
              indicator: indicator,
              state: PullRefreshIndicatorState(
                isHeader: true,
                phase: PullRefreshPhase.idle,
                offset: 0,
                visualOffset: offset,
                triggerDistance: 80,
              ),
              layout: indicatorStyleLayout(style),
              geometry: indicatorStyleLayout(style).geometry(offset, 56),
              behindContent: false,
              visible: isHeader,
            ),
            footer: (
              indicator: indicator,
              state: PullRefreshIndicatorState(
                isHeader: false,
                phase: PullRefreshPhase.idle,
                offset: 0,
                visualOffset: offset,
                triggerDistance: 80,
              ),
              layout: indicatorStyleLayout(style),
              geometry: indicatorStyleLayout(style).geometry(offset, 56),
              behindContent: false,
              visible: !isHeader,
            ),
            pullDown: isHeader,
            contentOffset: offset,
            nativeOverscroll: 0,
            child: const SizedBox.expand(
              child: ColoredBox(color: Colors.white),
            ),
          ),
        );
        await render(.01);
        final before = tester.getRect(find.byKey(_indicatorKey));
        await render(0);
        final after = tester.getRect(find.byKey(_indicatorKey));
        expect((after.top - before.top).abs(), lessThanOrEqualTo(.011));
        expect((after.height - before.height).abs(), lessThanOrEqualTo(.011));
        expect(after.height, 56);
        if (style != PullRefreshStyle.fixed) {
          final viewport = tester.getRect(find.byType(PullRefreshLayout));
          expect(
            isHeader ? after.bottom : after.top,
            isHeader ? viewport.top : viewport.bottom,
          );
        }
      });
    }
  }

  for (final isHeader in [true, false]) {
    for (final visibility in [
      PullRefreshVisibility.hidden,
      PullRefreshVisibility.processing,
    ]) {
      testWidgets(
        'visibility does not control content motion: header=$isHeader $visibility',
        (tester) async {
          final task = Completer<void>();
          final indicator = PullRefreshIndicator(
            style: PullRefreshStyle.follow,
            visibility: visibility,
            builder: _indicator,
          );
          await _mount(
            tester,
            PullRefresh(
              onRefresh: isHeader ? () => task.future : null,
              onLoad: isHeader ? null : () => task.future,
              header: isHeader ? indicator : const PullRefreshIndicator(),
              footer: isHeader ? const PullRefreshIndicator() : indicator,
              child: const Center(key: _bodyKey, child: Text('content')),
            ),
          );
          final body = find.byKey(_bodyKey);
          final originalTop = tester.getTopLeft(body).dy;
          final gesture = await _drag(tester, isHeader ? 150 : -150);
          final pulledTop = tester.getTopLeft(body).dy;
          expect((pulledTop - originalTop).abs(), greaterThan(0));
          expect(find.byKey(_indicatorKey), findsNothing);
          await gesture.up();
          await tester.pump();
          expect(tester.getTopLeft(body).dy, pulledTop);
          await tester.pumpAndSettle();
          final heldTop = tester.getTopLeft(body).dy;
          expect((heldTop - originalTop).abs(), closeTo(56, .001));
          task.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump();
          expect(find.byKey(_indicatorKey), findsNothing);
          expect(tester.getTopLeft(body).dy, heldTop);
          await tester.pumpAndSettle();
          expect(tester.getTopLeft(body).dy, originalTop);
        },
      );
    }
  }

  for (final isHeader in [true, false]) {
    testWidgets('removed callback cancels an armed pull: header=$isHeader', (
      tester,
    ) async {
      final enabled = ValueNotifier(true);
      addTearDown(enabled.dispose);
      var calls = 0;
      Future<void> run() async => calls++;
      await _mount(
        tester,
        ValueListenableBuilder<bool>(
          valueListenable: enabled,
          builder: (context, value, _) => PullRefresh(
            onRefresh: isHeader && value ? run : null,
            onLoad: !isHeader && value ? run : null,
            header: const PullRefreshIndicator(style: PullRefreshStyle.follow),
            footer: const PullRefreshIndicator(style: PullRefreshStyle.follow),
            child: const Center(key: _bodyKey, child: Text('content')),
          ),
        ),
      );
      final body = find.byKey(_bodyKey);
      final originalTop = tester.getTopLeft(body).dy;
      final gesture = await _drag(tester, isHeader ? 150 : -150);
      enabled.value = false;
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(tester.getTopLeft(body).dy, originalTop);
    });
  }

  for (final isHeader in [true, false]) {
    for (final dragStyle in [PullRefreshStyle.fixed, PullRefreshStyle.follow]) {
      for (final processingStyle in [
        PullRefreshStyle.fixed,
        PullRefreshStyle.follow,
      ]) {
        testWidgets(
          'content transitions without jumps: header=$isHeader $dragStyle to $processingStyle',
          (tester) async {
            final task = Completer<void>();
            final indicator = PullRefreshIndicator(
              style: dragStyle,
              processingStyle: processingStyle,
              completeDuration: const Duration(milliseconds: 200),
              builder: _indicator,
            );
            await _mount(
              tester,
              PullRefresh(
                onRefresh: isHeader ? () => task.future : null,
                onLoad: isHeader ? null : () => task.future,
                header: isHeader ? indicator : const PullRefreshIndicator(),
                footer: isHeader ? const PullRefreshIndicator() : indicator,
                child: const Center(key: _bodyKey, child: Text('content')),
              ),
            );
            final originalTop = tester.getTopLeft(find.byKey(_bodyKey)).dy;
            double displacement() =>
                (tester.getTopLeft(find.byKey(_bodyKey)).dy - originalTop)
                    .abs();
            final gesture = await _drag(tester, isHeader ? 150 : -150);
            final pulled = displacement();
            expect(
              pulled,
              dragStyle == PullRefreshStyle.fixed ? 0 : greaterThan(0),
            );
            await gesture.up();
            await tester.pump();
            expect(displacement(), closeTo(pulled, .001));
            final target = processingStyle == PullRefreshStyle.fixed
                ? 0.0
                : 56.0;
            await tester.pump(const Duration(milliseconds: 100));
            if (pulled != target) {
              expect(
                (displacement() - target).abs(),
                lessThan((pulled - target).abs()),
              );
            } else {
              expect(displacement(), target);
            }
            await tester.pumpAndSettle();
            expect(displacement(), closeTo(target, .001));
            task.complete();
            await tester.pump();
            await tester.pump();
            await tester.pump();
            expect(displacement(), closeTo(target, .001));
            await tester.pump(const Duration(milliseconds: 201));
            expect(displacement(), closeTo(target, .001));
            await tester.pump();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 100));
            expect(
              displacement(),
              target == 0 ? 0 : inExclusiveRange(0, target),
            );
            await tester.pumpAndSettle();
            expect(displacement(), 0);
          },
        );
      }
    }
  }

  for (final isHeader in [true, false]) {
    for (final style in PullRefreshStyle.values) {
      testWidgets('custom indicator geometry: header=$isHeader style=$style', (
        tester,
      ) async {
        final task = Completer<void>();
        PullRefreshIndicatorState? state;
        final indicator = PullRefreshIndicator(
          extent: 64,
          style: style,
          visibility: style == PullRefreshStyle.fixed
              ? PullRefreshVisibility.always
              : PullRefreshVisibility.onDrag,
          processingStyle: PullRefreshStyle.fixed,
          builder: (context, value) {
            state = value;
            return _indicator(context, value);
          },
        );
        await _mount(
          tester,
          PullRefresh(
            onRefresh: isHeader ? () => task.future : null,
            onLoad: isHeader ? null : () => task.future,
            header: isHeader ? indicator : const PullRefreshIndicator(),
            footer: isHeader ? const PullRefreshIndicator() : indicator,
            child: const SizedBox.expand(
              child: ColoredBox(key: _bodyKey, color: Colors.white),
            ),
          ),
        );
        final original = tester.getRect(find.byKey(_bodyKey));
        final gesture = await _drag(tester, isHeader ? 150 : -150);
        expect(state!.phase, PullRefreshPhase.armed);
        expect(state!.isHeader, isHeader);
        expect(state!.progress, 1);
        final offset = state!.visualOffset;
        final rect = tester.getRect(find.byKey(_indicatorKey));
        final expectedPosition = switch (style) {
          PullRefreshStyle.follow => offset - 64,
          PullRefreshStyle.unFollow => math.min(0.0, offset - 64),
          _ => 0.0,
        };
        const expectedExtent = 64;
        expect(rect.height, closeTo(expectedExtent, .001));
        expect(
          isHeader ? rect.top - original.top : original.bottom - rect.bottom,
          closeTo(expectedPosition, .001),
        );
        expect(
          tester.getRect(find.byKey(_bodyKey)).top - original.top,
          closeTo(
            style == PullRefreshStyle.fixed ? 0 : (isHeader ? offset : -offset),
            .001,
          ),
        );
        final pulledRect = tester.getRect(find.byKey(_bodyKey));
        await gesture.up();
        await tester.pump();
        expect(state!.phase, PullRefreshPhase.processing);
        expect(state!.offset, 64);
        expect(tester.getRect(find.byKey(_bodyKey)), pulledRect);
        expect(tester.getRect(find.byKey(_indicatorKey)), rect);
        await tester.pumpAndSettle();
        final processingRect = tester.getRect(find.byKey(_indicatorKey));
        expect(
          isHeader ? processingRect.top : processingRect.bottom,
          isHeader ? original.top : original.bottom,
        );
        expect(tester.getRect(find.byKey(_bodyKey)), original);
        task.complete();
        await tester.pumpAndSettle();
        expect(
          find.byKey(_indicatorKey),
          style == PullRefreshStyle.fixed ? findsOneWidget : findsNothing,
        );
      });
    }

    for (final visibility in PullRefreshVisibility.values) {
      testWidgets('indicator visibility: header=$isHeader $visibility', (
        tester,
      ) async {
        final task = Completer<void>();
        var calls = 0;
        Future<void> run() {
          calls++;
          return task.future;
        }

        final indicator = PullRefreshIndicator(
          visibility: visibility,
          builder: _indicator,
        );
        final alwaysVisible =
            visibility == PullRefreshVisibility.always ||
            visibility == PullRefreshVisibility.contentEmpty;
        await _mount(
          tester,
          PullRefresh(
            onRefresh: isHeader ? run : null,
            onLoad: isHeader ? null : run,
            header: isHeader ? indicator : const PullRefreshIndicator(),
            footer: isHeader ? const PullRefreshIndicator() : indicator,
            child: const Center(child: Text('content')),
          ),
        );
        expect(
          find.byKey(_indicatorKey),
          alwaysVisible ? findsOneWidget : findsNothing,
        );
        final gesture = await _drag(tester, isHeader ? 150 : -150);
        expect(
          find.byKey(_indicatorKey),
          alwaysVisible || visibility == PullRefreshVisibility.onDrag
              ? findsOneWidget
              : findsNothing,
        );
        await gesture.up();
        await tester.pump();
        expect(calls, 1);
        expect(
          find.byKey(_indicatorKey),
          visibility == PullRefreshVisibility.hidden
              ? findsNothing
              : findsOneWidget,
        );
        task.complete();
        await tester.pumpAndSettle();
        expect(
          find.byKey(_indicatorKey),
          alwaysVisible ? findsOneWidget : findsNothing,
        );
      });
    }
  }

  for (final position in [IndicatorPosition.above, IndicatorPosition.behind]) {
    for (final style in PullRefreshStyle.values) {
      for (final staticBody in [false, true]) {
        testWidgets(
          'nested indicator remains visible: $style $position static=$staticBody',
          (tester) async {
            final task = Completer<void>();
            const headerKey = ValueKey('header bottom');
            await _mount(
              tester,
              NestedScrollView(
                headerSliverBuilder: (context, _) => [
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                    sliver: const SliverAppBar(
                      expandedHeight: 200,
                      pinned: true,
                      bottom: PreferredSize(
                        preferredSize: Size.fromHeight(40),
                        child: SizedBox(height: 40, key: headerKey),
                      ),
                    ),
                  ),
                ],
                body: Builder(
                  builder: (context) => PullRefresh(
                    onRefresh: () => task.future,
                    header: PullRefreshIndicator(
                      builder: _indicator,
                      style: style,
                      position: position,
                    ),
                    child: ColoredBox(
                      key: _bodyKey,
                      color: Colors.white,
                      child: staticBody
                          ? const Center(child: Text('empty'))
                          : CustomScrollView(
                              slivers: [
                                SliverOverlapInjector(
                                  handle:
                                      NestedScrollView.sliverOverlapAbsorberHandleFor(
                                        context,
                                      ),
                                ),
                                SliverFixedExtentList(
                                  itemExtent: 50,
                                  delegate: SliverChildBuilderDelegate(
                                    (_, i) => Text('item $i'),
                                    childCount: 80,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            );
            final scrollable = staticBody
                ? null
                : tester.state<ScrollableState>(
                    find.descendant(
                      of: find.byKey(_bodyKey),
                      matching: find.byType(Scrollable),
                    ),
                  );
            final originalBody = tester.getRect(find.byKey(_bodyKey));
            final gesture = await _drag(
              tester,
              style == PullRefreshStyle.fixed ? kTouchSlop + 20 : 150,
            );
            if (style == PullRefreshStyle.fixed) {
              _expectNoFade();
              expect(tester.getRect(find.byKey(_bodyKey)), originalBody);
              expect(
                tester.getRect(find.byKey(_indicatorKey)).top,
                greaterThanOrEqualTo(
                  tester.getRect(find.byKey(headerKey)).bottom,
                ),
              );
              await gesture.moveBy(Offset(0, 150 - kTouchSlop - 20));
              await tester.pump();
              _expectNoFade();
            }
            void expectVisible() {
              final indicator = tester.getRect(find.byKey(_indicatorKey));
              final headerBottom = tester.getRect(find.byKey(headerKey)).bottom;
              expect(indicator.top, greaterThanOrEqualTo(headerBottom));
            }

            expectVisible();
            await gesture.up();
            await tester.pump();
            expectVisible();
            if (!staticBody) {
              expect(
                tester.state<ScrollableState>(
                  find.descendant(
                    of: find.byKey(_bodyKey),
                    matching: find.byType(Scrollable),
                  ),
                ),
                same(scrollable),
              );
            }
            task.complete();
            await tester.pumpAndSettle();
          },
        );
      }
    }
  }
  testWidgets('follow compensates native bouncing and preserves list state', (
    tester,
  ) async {
    final task = Completer<void>();
    PullRefreshIndicatorState? state;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () => task.future,
        header: PullRefreshIndicator(
          style: PullRefreshStyle.follow,
          builder: (context, value) {
            state = value;
            return _indicator(context, value);
          },
        ),
        child: ListView.builder(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          itemExtent: 50,
          itemCount: 80,
          itemBuilder: (_, i) => Text('item $i'),
        ),
      ),
    );
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    final originalTop = tester.getTopLeft(find.text('item 0')).dy;
    final gesture = await _drag(tester, 150);
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(scrollable.position.pixels, lessThan(0));
    expect(
      tester.getTopLeft(find.text('item 0')).dy - originalTop,
      closeTo(math.max(state!.visualOffset, -scrollable.position.pixels), .01),
    );
    expect(
      tester.getRect(find.byKey(_indicatorKey)).bottom,
      closeTo(tester.getTopLeft(find.text('item 0')).dy, .01),
    );
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)),
      same(scrollable),
    );
    await gesture.up();
    await tester.pump();
    task.complete();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'builder tracks drag, reversal, processing and success with task lock',
    (tester) async {
      final task = Completer<void>();
      PullRefreshIndicatorState? state;
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () => task.future,
          onLoad: () async {
            loads++;
          },
          header: PullRefreshIndicator(
            visibility: PullRefreshVisibility.always,
            completeDuration: const Duration(milliseconds: 200),
            builder: (context, value) {
              state = value;
              return _indicator(context, value);
            },
          ),
          child: const Center(child: Text('content')),
        ),
      );
      expect(state!.phase, PullRefreshPhase.idle);
      expect(state!.offset, 0);
      final gesture = await _drag(tester, 50);
      expect(state!.phase, PullRefreshPhase.drag);
      expect(state!.offset, 32);
      expect(state!.progress, .4);
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(state!.phase, PullRefreshPhase.armed);
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(state!.phase, PullRefreshPhase.drag);
      await gesture.moveBy(const Offset(0, 100));
      await gesture.up();
      await tester.pump();
      expect(state!.phase, PullRefreshPhase.processing);
      task.complete();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(state!.result, PullRefreshResult.success);
      final load = await _drag(tester, -150);
      await load.up();
      expect(loads, 0);
      await tester.pump(const Duration(milliseconds: 210));
      expect(state!.result, PullRefreshResult.success);
      await tester.pumpAndSettle();
      expect(state!.phase, PullRefreshPhase.idle);
    },
  );

  testWidgets('failed completion is visible and resets for retry', (
    tester,
  ) async {
    var calls = 0;
    final error = StateError('failed');
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          if (++calls == 1) throw error;
        },
        header: PullRefreshIndicator(
          builder: _indicator,
          completeDuration: const Duration(milliseconds: 200),
        ),
        child: const Center(child: Text('content')),
      ),
    );
    final first = await _drag(tester, 150);
    await first.up();
    await tester.pump();
    expect(tester.takeException(), same(error));
    expect(find.text('刷新失败'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 210));
    final retry = await _drag(tester, 150);
    await retry.up();
    await tester.pump();
    expect(find.text('刷新成功'), findsOneWidget);
    expect(calls, 2);
    await tester.pump(const Duration(milliseconds: 210));
  });

  testWidgets('always footer reports noMore and refresh restores loading', (
    tester,
  ) async {
    final hasMore = ValueNotifier(true);
    var loads = 0;
    await _mount(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: hasMore,
        builder: (_, value, _) => PullRefresh(
          hasMore: value,
          onRefresh: () async {
            hasMore.value = true;
          },
          onLoad: () async {
            loads++;
            hasMore.value = false;
          },
          footer: PullRefreshIndicator(
            builder: _indicator,
            visibility: PullRefreshVisibility.always,
            completeDuration: const Duration(milliseconds: 200),
          ),
          child: const Center(child: Text('content')),
        ),
      ),
    );
    final first = await _drag(tester, -150);
    await first.up();
    await tester.pump();
    expect(find.text('没有更多数据'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 210));
    final again = await _drag(tester, -150);
    await again.up();
    await tester.pump();
    expect(loads, 1);
    final refresh = await _drag(tester, 150);
    await refresh.up();
    await tester.pumpAndSettle();
    expect(find.text('没有更多数据'), findsNothing);
    expect(find.text('上拉加载'), findsOneWidget);
    await _mount(tester, const SizedBox());
    hasMore.dispose();
  });

  testWidgets('disposal during completion does not update disposed state', (
    tester,
  ) async {
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {},
        header: PullRefreshIndicator(
          builder: _indicator,
          completeDuration: const Duration(milliseconds: 200),
        ),
        child: const Center(child: Text('content')),
      ),
    );
    final gesture = await _drag(tester, 150);
    await gesture.up();
    await tester.pump();
    await _mount(tester, const SizedBox());
    await tester.pump(const Duration(milliseconds: 210));
    expect(tester.takeException(), isNull);
  });
}
