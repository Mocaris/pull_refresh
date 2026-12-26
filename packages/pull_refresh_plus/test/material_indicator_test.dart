import 'dart:async';

import 'package:flutter/material.dart'
    show
        MaterialApp,
        MaterialScrollBehavior,
        RefreshIndicator,
        RefreshProgressIndicator,
        Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/material_indicator.dart';

const _native = ValueKey('native');
const _ours = ValueKey('ours');
const _body = ValueKey('body');

Finder _disc(Key panel) => find.descendant(
  of: find.byKey(panel),
  matching: find.byType(RefreshProgressIndicator),
);

PullRefreshIndicatorState _state(Object mode, double offset) =>
    PullRefreshIndicatorState(
      isHeader: true,
      phase: mode is PullRefreshPhase ? mode : PullRefreshPhase.result,
      result: mode is PullRefreshResult ? mode : PullRefreshResult.none,
      noMore: mode == PullRefreshResult.noMore,
      offset: offset,
      triggerDistance: 80,
    );

void _expectNative(WidgetTester tester) {
  final native = tester.widget<RefreshProgressIndicator>(_disc(_native));
  final ours = tester.widget<RefreshProgressIndicator>(_disc(_ours));
  expect(
    ours.value,
    native.value == null ? isNull : closeTo(native.value!, .0001),
  );
  expect(
    ours.valueColor!.value!.toARGB32(),
    native.valueColor!.value!.toARGB32(),
  );
  expect(ours.indicatorMargin, native.indicatorMargin);
  expect(ours.indicatorPadding, native.indicatorPadding);
  final nativeRect = tester.getRect(_disc(_native));
  final ourRect = tester.getRect(_disc(_ours));
  expect(ourRect.top, closeTo(nativeRect.top, .001));
  expect(ourRect.size.width, closeTo(nativeRect.size.width, .001));
  expect(ourRect.size.height, closeTo(nativeRect.size.height, .001));
}

void main() {
  testWidgets('Material resets completed position before a new pointer moves', (
    tester,
  ) async {
    final state = ValueNotifier(_state(PullRefreshPhase.processing, 89));
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: 89,
            width: double.infinity,
            child: ValueListenableBuilder(
              valueListenable: state,
              builder: (context, value, _) =>
                  const PullMaterialHeader().build(context, value),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    state.value = _state(PullRefreshResult.success, 89);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    state.value = _state(PullRefreshPhase.idle, 0);
    await tester.pump();
    final disc = find.byType(RefreshProgressIndicator);
    expect(tester.widget<RefreshProgressIndicator>(disc).value, 0);
    expect(tester.getBottomRight(disc).dy, closeTo(0, .001));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getBottomRight(disc).dy, closeTo(0, .001));
    state.value = _state(PullRefreshPhase.drag, 40);
    await tester.pump();
    expect(tester.widget<RefreshProgressIndicator>(disc).value, .25);
    final position = tester.getRect(disc);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(disc), position);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Material resets exit scale immediately for a new pull', (
    tester,
  ) async {
    final state = ValueNotifier(_state(PullRefreshPhase.drag, 40));
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: 89,
              width: double.infinity,
              child: ValueListenableBuilder(
                valueListenable: state,
                builder: (context, value, _) =>
                    const PullMaterialHeader().build(context, value),
              ),
            ),
          ),
        ),
      ),
    );
    state.value = _state(PullRefreshResult.success, 89);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final scale = find.ancestor(
      of: find.byType(RefreshProgressIndicator),
      matching: find.byType(ScaleTransition),
    );
    expect(
      tester.widget<ScaleTransition>(scale).scale.value,
      closeTo(.5, .001),
    );
    state.value = _state(PullRefreshPhase.drag, 40);
    await tester.pump();
    expect(tester.widget<ScaleTransition>(scale).scale.value, 1);
    expect(
      tester
          .widget<RefreshProgressIndicator>(
            find.byType(RefreshProgressIndicator),
          )
          .value,
      .25,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final refresh in [false, true]) {
    testWidgets(
      'Material matches native drag, ${refresh ? 'snap and finish' : 'cancel'}',
      (tester) async {
        final task = Completer<void>();
        final state = ValueNotifier(_state(PullRefreshPhase.idle, 0));
        addTearDown(state.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Row(
                children: [
                  Expanded(
                    child: ScrollConfiguration(
                      behavior: const MaterialScrollBehavior().copyWith(
                        overscroll: false,
                      ),
                      child: RefreshIndicator(
                        key: _native,
                        onRefresh: () => task.future,
                        child: ListView.builder(
                          physics: const ClampingScrollPhysics(),
                          itemExtent: 40,
                          itemCount: 40,
                          itemBuilder: (_, index) => Text('$index'),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRect(
                      key: _ours,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          height: const PullMaterialHeader().extent,
                          width: double.infinity,
                          child: ValueListenableBuilder(
                            valueListenable: state,
                            builder: (context, value, _) =>
                                const PullMaterialHeader().build(
                                  context,
                                  value,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        final gesture = await tester.startGesture(const Offset(200, 200));
        for (final distance in [60.0, if (refresh) 160.0]) {
          await gesture.moveBy(Offset(0, distance));
          await tester.pump();
          final value = tester
              .widget<RefreshProgressIndicator>(_disc(_native))
              .value!;
          // Match normalized drag progress; PullRefresh retains its configurable trigger.
          state.value = _state(
            refresh && value >= .5
                ? PullRefreshPhase.armed
                : PullRefreshPhase.drag,
            value / .75 * 80 * 1.5,
          );
          await tester.pump();
          _expectNative(tester);
          expect(
            tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
            1,
          );
        }
        state.value = _state(
          refresh ? PullRefreshPhase.ready : PullRefreshPhase.retracting,
          0,
        );
        await gesture.up();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 75));
        _expectNative(tester);
        await tester.pump(const Duration(milliseconds: 75));
        await tester.pump(const Duration(milliseconds: 1));
        if (refresh) {
          state.value = _state(PullRefreshPhase.processing, 89);
          await tester.pump();
          _expectNative(tester);
          task.complete();
          state.value = _state(PullRefreshResult.success, 89);
          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          _expectNative(tester);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 1));
          expect(_disc(_native), findsNothing);
          expect(tester.getSize(_disc(_ours)).height, 49);
          expect(tester.getRect(_disc(_ours)).height, closeTo(0, .001));
        } else {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 1));
          expect(_disc(_native), findsNothing);
          expect(tester.getBottomRight(_disc(_ours)).dy, closeTo(0, .001));
          task.complete();
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }

  for (final axisDirection in AxisDirection.values) {
    for (final header in [true, false]) {
      testWidgets(
        'Material starts the next pull at its edge: $axisDirection header=$header',
        (tester) async {
          final axis = axisDirectionToAxis(axisDirection);
          final reversed =
              axisDirection == AxisDirection.up ||
              axisDirection == AxisDirection.left;
          final sign = (header != reversed) ? 1.0 : -1.0;
          var calls = 0;
          Future<void> run() async {
            calls++;
          }

          await tester.pumpWidget(
            MaterialApp(
              home: PullRefresh(
                scrollDirection: axis,
                reverse: reversed,
                header: const PullMaterialHeader(),
                footer: const PullMaterialFooter(),
                onRefresh: header ? run : null,
                onLoad: header ? null : run,
                child: const SizedBox.expand(key: _body),
              ),
            ),
          );
          final body = tester.getRect(find.byKey(_body));
          Offset movement(double distance) => axis == Axis.vertical
              ? Offset(0, sign * distance)
              : Offset(sign * distance, 0);
          final first = await tester.startGesture(const Offset(400, 300));
          await first.moveBy(movement(160));
          await tester.pump();
          await first.up();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
          await tester.pump();
          expect(calls, 1);
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pump();
          // The disc has finished shrinking while the outer spring is retracting.
          expect(
            tester
                .widget<MaterialIndicatorView>(
                  find.byType(MaterialIndicatorView),
                )
                .state
                .result,
            PullRefreshResult.success,
          );
          final next = await tester.startGesture(const Offset(400, 300));
          await tester.pump();
          final disc = find.byType(RefreshProgressIndicator);
          expect(tester.widget<RefreshProgressIndicator>(disc).value, 0);
          final edge = tester.getCenter(disc);
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.getCenter(disc), edge);
          await next.moveBy(movement(40));
          await tester.pump();
          final dragState = tester
              .widget<MaterialIndicatorView>(find.byType(MaterialIndicatorView))
              .state;
          expect(
            tester.widget<RefreshProgressIndicator>(disc).value,
            closeTo(
              dragState.offset / (dragState.triggerDistance * 1.5) * .75,
              .0001,
            ),
          );
          final pulled = tester.getCenter(disc);
          expect(
            axis == Axis.vertical
                ? (pulled.dy - edge.dy) * sign
                : (pulled.dx - edge.dx) * sign,
            greaterThan(0),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.getCenter(disc), pulled);
          expect(tester.getRect(find.byKey(_body)), body);
          await next.up();
          await tester.pumpAndSettle();
          expect(calls, 1);
          expect(disc, findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Material cancels without moving fixed content: $axisDirection header=$header',
        (tester) async {
          final axis = axisDirectionToAxis(axisDirection);
          final reversed =
              axisDirection == AxisDirection.up ||
              axisDirection == AxisDirection.left;
          final sign = (header != reversed) ? 1.0 : -1.0;
          var calls = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: PullRefresh(
                  scrollDirection: axis,
                  reverse: reversed,
                  header: const PullMaterialHeader(),
                  footer: const PullMaterialFooter(),
                  onRefresh: () async => calls++,
                  onLoad: () async => calls++,
                  child: const SizedBox.expand(key: _body),
                ),
              ),
            ),
          );
          final original = tester.getRect(find.byKey(_body));
          final gesture = await tester.startGesture(const Offset(400, 300));
          await gesture.moveBy(
            axis == Axis.vertical ? Offset(0, sign * 70) : Offset(sign * 70, 0),
          );
          await tester.pump();
          final disc = find.byType(RefreshProgressIndicator);
          final before = tester.getCenter(disc);
          await gesture.up();
          await tester.pump();
          expect(disc, findsOneWidget);
          expect(tester.getCenter(disc), before);
          await tester.pump(const Duration(milliseconds: 100));
          final after = tester.getCenter(disc);
          expect(
            axis == Axis.vertical
                ? (after.dy - before.dy) * sign
                : (after.dx - before.dx) * sign,
            lessThan(0),
          );
          expect(tester.getRect(find.byKey(_body)), original);
          expect(calls, 0);
          await tester.pumpAndSettle();
          expect(disc, findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final reduced in [false, true]) {
    testWidgets(
      'Material awaits snap and exit under task lock: reduced=$reduced',
      (tester) async {
        final task = Completer<void>();
        final events = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: PullRefresh(
                  header: PullMaterialHeader(
                    onStart: (_) => events.add('start'),
                    onEnd: (_) => events.add('end'),
                  ),
                  onRefresh: () {
                    events.add('task');
                    return task.future;
                  },
                  child: const SizedBox.expand(key: _body),
                ),
              ),
            ),
          ),
        );
        final gesture = await tester.startGesture(const Offset(400, 300));
        await gesture.moveBy(const Offset(0, 160));
        await tester.pump();
        await gesture.up();
        await tester.pump();
        if (!reduced) {
          expect(events, ['start']);
          expect(
            tester
                .widget<RefreshProgressIndicator>(
                  find.byType(RefreshProgressIndicator),
                )
                .value,
            isNotNull,
          );
          await tester.pump(const Duration(milliseconds: 149));
          expect(events, ['start']);
          await tester.pump(const Duration(milliseconds: 1));
        }
        expect(events, ['start', 'task']);
        expect(
          tester
              .widget<RefreshProgressIndicator>(
                find.byType(RefreshProgressIndicator),
              )
              .value,
          isNull,
        );
        task.complete();
        await tester.pump();
        await tester.pump();
        if (!reduced) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(events, ['start', 'task']);
          expect(find.byType(RefreshProgressIndicator), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
        expect(events, ['start', 'task', 'end']);
        expect(find.byType(RefreshProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
