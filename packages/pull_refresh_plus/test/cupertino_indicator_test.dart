import 'dart:async';

import 'package:flutter/cupertino.dart'
    show
        CupertinoActivityIndicator,
        CupertinoSliverRefreshControl,
        RefreshIndicatorMode;
import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/styles/indicator_viewport.dart';

const _native = ValueKey('native');
const _ours = ValueKey('ours');
const _body = ValueKey('body');

Finder _spinner(Key panel) => find.descendant(
  of: find.byKey(panel),
  matching: find.byType(CupertinoActivityIndicator),
);

PullRefreshIndicatorState _state(
  Object mode,
  double offset, {
  double? visual,
}) => PullRefreshIndicatorState(
  isHeader: true,
  phase: mode is PullRefreshPhase ? mode : PullRefreshPhase.result,
  result: mode is PullRefreshResult ? mode : PullRefreshResult.none,
  noMore: mode == PullRefreshResult.noMore,
  offset: offset,
  visualOffset: visual,
  triggerDistance: 80,
);

RefreshIndicatorMode _nativeMode(PullRefreshIndicatorState state) =>
    switch (state.phase) {
      PullRefreshPhase.idle => RefreshIndicatorMode.inactive,
      PullRefreshPhase.drag => RefreshIndicatorMode.drag,
      PullRefreshPhase.armed ||
      PullRefreshPhase.ready => RefreshIndicatorMode.armed,
      PullRefreshPhase.processing => RefreshIndicatorMode.refresh,
      _ =>
        state.visualOffset <= 8
            ? RefreshIndicatorMode.inactive
            : RefreshIndicatorMode.done,
    };

void main() {
  for (final header in [true, false]) {
    testWidgets(
      'default Cupertino reveals ticks in the pulled space: header=$header',
      (tester) async {
        final controller = PullRefreshController();
        addTearDown(controller.dispose);
        var calls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PullRefresh(
                controller: controller,
                header: const PullCupertinoHeader(),
                footer: const PullCupertinoFooter(),
                onRefresh: () => calls++,
                onLoad: () => calls++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        final gesture = await tester.startGesture(const Offset(400, 300));
        await gesture.moveBy(Offset(0, header ? 65 : -65));
        await tester.pump();
        final state = header
            ? controller.headerState!
            : controller.footerState!;
        final viewport = tester.widget<IndicatorViewport>(
          find.byType(IndicatorViewport),
        );
        expect(state.phase, PullRefreshPhase.drag);
        expect(state.visualOffset, lessThan(60));
        expect(viewport.geometry.extent, state.visualOffset);
        expect(viewport.geometry.position, 0);
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(calls, 0);
      },
    );
  }

  testWidgets(
    'Cupertino matches native ticks, opacity, placement and result radius',
    (tester) async {
      final state = ValueNotifier(_state(PullRefreshPhase.idle, 0));
      addTearDown(state.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: state,
              builder: (context, value, _) => Row(
                children: [
                  Expanded(
                    child: SizedBox.expand(
                      key: _native,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          height: value.visualOffset,
                          width: double.infinity,
                          child:
                              CupertinoSliverRefreshControl.buildRefreshIndicator(
                                context,
                                _nativeMode(value),
                                value.visualOffset,
                                80,
                                60,
                              ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SizedBox.expand(
                      key: _ours,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          height: const PullCupertinoHeader().extent,
                          width: double.infinity,
                          child: const PullCupertinoHeader().build(
                            context,
                            value,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      for (final mode in [
        PullRefreshPhase.idle,
        PullRefreshPhase.drag,
        PullRefreshPhase.armed,
        PullRefreshPhase.ready,
        PullRefreshPhase.processing,
        PullRefreshResult.success,
        PullRefreshResult.failure,
      ]) {
        for (final distance in [
          0.0,
          4.0,
          8.0,
          9.0,
          16.0,
          28.0,
          40.0,
          60.0,
          80.0,
          120.0,
        ]) {
          if (mode == PullRefreshPhase.idle && distance > 0) continue;
          if (mode == PullRefreshPhase.drag && distance == 0) continue;
          state.value = _state(mode, distance);
          await tester.pump();
          final native = _spinner(_native);
          final ours = _spinner(_ours);
          if (native.evaluate().isEmpty) {
            expect(ours, findsNothing);
            continue;
          }
          final expected = tester.widget<CupertinoActivityIndicator>(native);
          final actual = tester.widget<CupertinoActivityIndicator>(ours);
          expect(actual.radius, expected.radius);
          expect(actual.progress, expected.progress);
          expect(actual.animating, expected.animating);
          expect(actual.color, expected.color);
          final nativeRect = tester
              .getRect(native)
              .shift(-tester.getTopLeft(find.byKey(_native)));
          final ourRect = tester
              .getRect(ours)
              .shift(-tester.getTopLeft(find.byKey(_ours)));
          expect(ourRect, nativeRect);
          if (mode == PullRefreshPhase.drag) {
            final nativeOpacity = find.descendant(
              of: find.byKey(_native),
              matching: find.byType(Opacity),
            );
            final ourOpacity = find.descendant(
              of: find.byKey(_ours),
              matching: find.byType(Opacity),
            );
            expect(
              tester.widget<Opacity>(ourOpacity).opacity,
              tester.widget<Opacity>(nativeOpacity).opacity,
            );
          }
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Cupertino cancellation preserves and retracts the last pull progress',
    (tester) async {
      final state = ValueNotifier(
        _state(PullRefreshPhase.drag, 40, visual: 20),
      );
      addTearDown(state.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 60,
              child: ValueListenableBuilder(
                valueListenable: state,
                builder: (context, value, _) =>
                    const PullCupertinoHeader().build(context, value),
              ),
            ),
          ),
        ),
      );
      final spinner = find.byType(CupertinoActivityIndicator);
      for (final (mode, offset, visual, progress) in [
        (PullRefreshPhase.retracting, 0.0, 20.0, .5),
        (PullRefreshPhase.retracting, 0.0, 10.0, .25),
        (PullRefreshPhase.drag, 16.0, 8.0, .2),
        (PullRefreshPhase.retracting, 0.0, 8.0, .2),
        (PullRefreshPhase.retracting, 0.0, 4.0, .1),
      ]) {
        state.value = _state(mode, offset, visual: visual);
        await tester.pump();
        expect(
          tester.widget<CupertinoActivityIndicator>(spinner).progress,
          progress,
        );
        expect(
          tester.widget<CupertinoActivityIndicator>(spinner).animating,
          isFalse,
        );
      }
      state.value = _state(PullRefreshPhase.idle, 0);
      await tester.pump();
      expect(spinner, findsNothing);
    },
  );

  for (final axisDirection in AxisDirection.values) {
    for (final header in [true, false]) {
      for (final style in PullRefreshStyle.values) {
        testWidgets(
          'Cupertino cancels and finishes: $axisDirection header=$header $style',
          (tester) async {
            final axis = axisDirectionToAxis(axisDirection);
            final reversed =
                axisDirection == AxisDirection.up ||
                axisDirection == AxisDirection.left;
            final sign = header != reversed ? 1.0 : -1.0;
            final task = Completer<void>();
            final events = <String>[];
            final indicator = header
                ? PullCupertinoHeader(
                    style: style,
                    onStart: (_) => events.add('start'),
                    onEnd: (_) => events.add('end'),
                  )
                : PullCupertinoFooter(
                    style: style,
                    onStart: (_) => events.add('start'),
                    onEnd: (_) => events.add('end'),
                  );
            Future<void> run() {
              events.add('task');
              return task.future;
            }

            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: PullRefresh(
                    scrollDirection: axis,
                    reverse: reversed,
                    header: indicator,
                    footer: indicator,
                    onRefresh: header ? run : null,
                    onLoad: header ? null : run,
                    child: const SizedBox.expand(key: _body),
                  ),
                ),
              ),
            );
            final original = tester.getRect(find.byKey(_body));
            final spinner = find.byType(CupertinoActivityIndicator);
            final short = await tester.startGesture(const Offset(400, 300));
            await short.moveBy(
              axis == Axis.vertical
                  ? Offset(0, sign * 65)
                  : Offset(sign * 65, 0),
            );
            await tester.pump();
            final progress = tester
                .widget<CupertinoActivityIndicator>(spinner)
                .progress;
            final before = tester.getRect(spinner);
            await short.up();
            await tester.pump();
            expect(spinner, findsOneWidget);
            expect(
              tester.widget<CupertinoActivityIndicator>(spinner).progress,
              progress,
            );
            expect(tester.getRect(spinner), before);
            await tester.pump(const Duration(milliseconds: 80));
            expect(
              tester.widget<CupertinoActivityIndicator>(spinner).progress,
              lessThan(progress),
            );
            expect(events, isEmpty);
            await tester.pumpAndSettle();
            expect(spinner, findsNothing);
            expect(tester.getRect(find.byKey(_body)), original);

            final pull = await tester.startGesture(const Offset(400, 300));
            await pull.moveBy(
              axis == Axis.vertical
                  ? Offset(0, sign * 160)
                  : Offset(sign * 160, 0),
            );
            await tester.pump();
            expect(
              tester.widget<CupertinoActivityIndicator>(spinner).animating,
              isTrue,
            );
            expect(
              tester.widget<CupertinoActivityIndicator>(spinner).radius,
              14,
            );
            expect(events, isEmpty);
            await pull.up();
            await tester.pump();
            expect(events, ['start', 'task']);
            await tester.pump(const Duration(milliseconds: 600));
            final held = tester.getRect(find.byKey(_body));
            if (style == PullRefreshStyle.fixed) expect(held, original);
            task.complete();
            await tester.pump();
            await tester.pump();
            await tester.pump();
            expect(events, ['start', 'task', 'end']);
            expect(
              tester.widget<CupertinoActivityIndicator>(spinner).radius,
              closeTo(10.5, .01),
            );
            await tester.pump(const Duration(milliseconds: 80));
            expect(
              tester.widget<CupertinoActivityIndicator>(spinner).radius,
              lessThan(10.5),
            );
            if (style == PullRefreshStyle.fixed) {
              expect(tester.getRect(find.byKey(_body)), original);
            }
            await tester.pumpAndSettle();
            expect(spinner, findsNothing);
            expect(tester.getRect(find.byKey(_body)), original);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final reduced in [false, true]) {
    testWidgets(
      'Cupertino processing visibility preserves result retraction: reduced=$reduced',
      (tester) async {
        final task = Completer<void>();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: PullRefresh(
                  header: const PullCupertinoHeader(
                    visibility: PullRefreshVisibility.processing,
                  ),
                  onRefresh: () => task.future,
                  child: const SizedBox.expand(key: _body),
                ),
              ),
            ),
          ),
        );
        final spinner = find.byType(CupertinoActivityIndicator);
        final gesture = await tester.startGesture(const Offset(400, 300));
        await gesture.moveBy(const Offset(0, 160));
        await tester.pump();
        expect(spinner, findsNothing);
        await gesture.up();
        await tester.pump();
        expect(
          tester.widget<CupertinoActivityIndicator>(spinner).animating,
          !reduced,
        );
        await tester.pump(const Duration(milliseconds: 600));
        task.complete();
        await tester.pump();
        await tester.pump();
        await tester.pump();
        if (!reduced) expect(spinner, findsOneWidget);
        await tester.pumpAndSettle();
        expect(spinner, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
