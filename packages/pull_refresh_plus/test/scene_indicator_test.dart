import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Colors, MaterialApp;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/delivery_indicator.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/phoenix_indicator.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/scene_indicator_view.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/taurus_indicator.dart';

import 'reference/easy_delivery_indicator.dart';
import 'reference/easy_phoenix_indicator.dart';
import 'reference/easy_scene_support.dart' as reference;
import 'reference/easy_taurus_indicator.dart';

const _ours = ValueKey('scene ours');
const _native = ValueKey('scene native');

Future<List<int>> _pixels(WidgetTester tester, Key key) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final result = bytes!.buffer.asUint8List().toList();
    image.dispose();
    return result;
  }))!;
}

PullRefreshIndicator _indicator(
  String name,
  bool header, {
  PullRefreshIndicatorCallback? onEnd,
}) => switch (name) {
  'Phoenix' =>
    header ? PullPhoenixHeader(onEnd: onEnd) : PullPhoenixFooter(onEnd: onEnd),
  'Taurus' =>
    header ? PullTaurusHeader(onEnd: onEnd) : PullTaurusFooter(onEnd: onEnd),
  _ =>
    header
        ? PullDeliveryHeader(onEnd: onEnd)
        : PullDeliveryFooter(onEnd: onEnd),
};

void main() {
  for (final name in ['Phoenix', 'Taurus', 'Delivery']) {
    for (final reverse in [false, true]) {
      for (final width in [320.0, 600.0]) {
        testWidgets(
          '$name matches pinned geometry and motion: reverse=$reverse width=$width',
          (tester) async {
            final trigger = name == 'Delivery' ? 150.0 : 100.0;
            final nativeState = reference.IndicatorState(
              actualTriggerOffset: trigger,
            );
            final nativeRandom = math.Random(17);
            final ourRandom = math.Random(17);
            Future<void> render(PullRefreshPhase mode, double offset) async {
              final nativeMode = reference.IndicatorMode.values[mode.index];
              final changed = nativeState.mode != nativeMode;
              nativeState.mode = nativeMode;
              nativeState.offset = offset;
              if (changed) nativeState.notifier.notify(nativeMode, offset);
              final state = PullRefreshIndicatorState(
                isHeader: !reverse,
                phase: mode,
                result:
                    mode == PullRefreshPhase.result ||
                        mode == PullRefreshPhase.ending
                    ? PullRefreshResult.success
                    : PullRefreshResult.none,
                offset: offset,
                visualOffset: offset,
                triggerDistance: 80,
              );
              final ours = switch (name) {
                'Phoenix' => PhoenixIndicatorView(
                  state: state,
                  phase: mode,
                  triggerOffset: trigger,
                  reverse: reverse,
                  skyColor: Colors.blue,
                ),
                'Taurus' => TaurusIndicatorView(
                  state: state,
                  phase: mode,
                  triggerOffset: trigger,
                  reverse: reverse,
                  random: ourRandom,
                ),
                _ => DeliveryIndicatorView(
                  state: state,
                  phase: mode,
                  triggerOffset: trigger,
                  reverse: reverse,
                ),
              };
              final native = switch (name) {
                'Phoenix' => ReferencePhoenixIndicator(
                  state: nativeState,
                  reverse: reverse,
                  skyColor: Colors.blue,
                ),
                'Taurus' => ReferenceTaurusIndicator(
                  state: nativeState,
                  reverse: reverse,
                  random: nativeRandom,
                ),
                _ => ReferenceDeliveryIndicator(
                  state: nativeState,
                  reverse: reverse,
                ),
              };
              Widget panel(Key key, Widget child) => RepaintBoundary(
                key: key,
                child: SizedBox(width: width, height: offset, child: child),
              );
              await tester.pumpWidget(
                MaterialApp(
                  home: OverflowBox(
                    minWidth: width * 2,
                    maxWidth: width * 2,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [panel(_ours, ours), panel(_native, native)],
                    ),
                  ),
                ),
              );
            }

            await render(PullRefreshPhase.drag, 20);
            for (final (mode, offset, wait)
                in <(PullRefreshPhase, double, int)>[
                  (PullRefreshPhase.drag, 20, 0),
                  (PullRefreshPhase.drag, 60, 0),
                  (PullRefreshPhase.armed, 100, 0),
                  (PullRefreshPhase.armed, 180, 0),
                  (PullRefreshPhase.ready, trigger, 100),
                  (PullRefreshPhase.ready, trigger, 200),
                  (PullRefreshPhase.processing, trigger, 100),
                  (PullRefreshPhase.processing, trigger, 250),
                  (PullRefreshPhase.processing, trigger, 650),
                  (PullRefreshPhase.processing, trigger, 250),
                  (PullRefreshPhase.result, trigger, 125),
                  (PullRefreshPhase.result, trigger, 125),
                  (PullRefreshPhase.ending, trigger, 100),
                  (PullRefreshPhase.ending, trigger, 400),
                ]) {
              await render(mode, offset);
              if (wait > 0) await tester.pump(Duration(milliseconds: wait));
              expect(
                await _pixels(tester, _ours),
                await _pixels(tester, _native),
                reason: '$mode offset=$offset wait=$wait',
              );
            }
            await tester.pumpWidget(const SizedBox.shrink());
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    for (final header in [true, false]) {
      test('$name defaults match the original role: header=$header', () {
        final indicator = _indicator(name, header);
        expect(indicator.style, PullRefreshStyle.follow);
        expect(indicator.extent, name == 'Delivery' ? 150 : 100);
        expect(indicator.completeDuration.inMilliseconds, switch (name) {
          'Phoenix' => 1000,
          'Taurus' => 250,
          _ => 100,
        });
        expect(indicator.keepVisibleDuringRetraction, isTrue);
      });
      for (final reduced in [false, true]) {
        testWidgets(
          '$name completes its animation under the task lock: header=$header reduced=$reduced',
          (tester) async {
            final task = Completer<void>();
            var ended = false;
            var calls = 0;
            final indicator = _indicator(
              name,
              header,
              onEnd: (_) {
                ended = true;
              },
            );
            Future<void> run() {
              calls++;
              return task.future;
            }

            await tester.pumpWidget(
              MaterialApp(
                home: MediaQuery(
                  data: MediaQueryData(disableAnimations: reduced),
                  child: PullRefresh(
                    header: indicator,
                    footer: indicator,
                    onRefresh: header ? run : null,
                    onLoad: header ? null : run,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            );
            await tester.drag(
              find.byType(PullRefresh),
              Offset(0, header ? 160 : -160),
            );
            await tester.pump();
            expect(calls, 1);
            task.complete();
            await tester.pump();
            await tester.pump();
            expect(ended, isFalse);
            final dwell = indicator.completeDuration;
            await tester.pump(dwell - const Duration(milliseconds: 1));
            expect(ended, isFalse);
            await tester.pump(const Duration(milliseconds: 1));
            await tester.pump();
            if (name == 'Delivery' && !reduced) {
              expect(ended, isFalse);
              await tester.pump(const Duration(milliseconds: 499));
              expect(ended, isFalse);
              await tester.pump(const Duration(milliseconds: 1));
            }
            await tester.pumpAndSettle();
            expect(ended, isTrue);
            expect(find.byType(SceneIndicatorView), findsNothing);
            expect(find.text(header ? '刷新成功' : '加载成功'), findsNothing);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets(
      '$name resets/disposes its controllers and honors reduced motion',
      (tester) async {
        final indicator = _indicator(name, true);
        Future<void> render(Object mode, {bool mediaReduced = false}) =>
            tester.pumpWidget(
              MaterialApp(
                home: MediaQuery(
                  data: MediaQueryData(disableAnimations: mediaReduced),
                  child: SizedBox(
                    height: 150,
                    child: Builder(
                      builder: (context) => indicator.build(
                        context,
                        PullRefreshIndicatorState(
                          isHeader: true,
                          phase: mode is PullRefreshPhase
                              ? mode
                              : PullRefreshPhase.result,
                          result: mode is PullRefreshResult
                              ? mode
                              : PullRefreshResult.none,
                          offset: 150,
                          visualOffset: 150,
                          triggerDistance: 80,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
        await render(PullRefreshPhase.ready);
        await tester.pump(const Duration(milliseconds: 300));
        await render(PullRefreshPhase.processing);
        await tester.pump(const Duration(milliseconds: 100));
        await render(PullRefreshPhase.processing, mediaReduced: true);
        await tester.pumpAndSettle();
        await render(PullRefreshPhase.drag);
        await tester.pumpAndSettle();
        await render(PullRefreshResult.success);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '$name stops ticking when an always-visible footer has no more data',
      (tester) async {
        final footer = switch (name) {
          'Phoenix' => const PullPhoenixFooter(
            visibility: PullRefreshVisibility.always,
          ),
          'Taurus' => const PullTaurusFooter(
            visibility: PullRefreshVisibility.always,
          ),
          _ => const PullDeliveryFooter(
            visibility: PullRefreshVisibility.always,
          ),
        };
        await tester.pumpWidget(
          MaterialApp(
            home: PullRefresh(
              footer: footer,
              hasMore: false,
              onLoad: () async {},
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'scene follows core phases without starting its own result clock',
    (tester) async {
      PullRefreshPhase? phase;
      Future<void> render(Object mode, PullRefreshPhase lifecycle) =>
          tester.pumpWidget(
            MaterialApp(
              home: SceneIndicatorView(
                state: PullRefreshIndicatorState(
                  isHeader: true,
                  result: mode is PullRefreshResult
                      ? mode
                      : PullRefreshResult.none,
                  phase: lifecycle,
                  offset: 100,
                  triggerDistance: 80,
                ),
                builder: (context, mode, reduced) {
                  phase = mode;
                  return const SizedBox.shrink();
                },
              ),
            ),
          );
      await render(PullRefreshResult.success, PullRefreshPhase.result);
      expect(phase, PullRefreshPhase.result);
      await tester.pump(const Duration(milliseconds: 99));
      expect(phase, PullRefreshPhase.result);
      await tester.pump(const Duration(milliseconds: 1));
      expect(phase, PullRefreshPhase.result);
      await render(PullRefreshResult.success, PullRefreshPhase.ending);
      expect(phase, PullRefreshPhase.ending);
      await render(PullRefreshPhase.drag, PullRefreshPhase.drag);
      expect(phase, PullRefreshPhase.drag);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
