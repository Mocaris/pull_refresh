import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart'
    show
        CircularProgressIndicator,
        Colors,
        MaterialApp,
        RefreshProgressIndicator;
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/bezier_background.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/bezier_circle_painters.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/bezier_hour_glass.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/water_drop_material_painters.dart';
import 'package:pull_refresh_plus/src/indicator/styles/indicator_viewport.dart';

import 'reference/easy_bezier_circle_painters.dart';
import 'reference/easy_bezier_clippers.dart';
import 'reference/smart_water_material_painters.dart';

Future<List<int>> _pixels(
  CustomPainter painter, {
  Size size = const Size(320, 100),
}) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final pixels = data!.buffer.asUint8List().toList();
  image.dispose();
  picture.dispose();
  return pixels;
}

class _PathPainter extends CustomPainter {
  _PathPainter(this.path);
  final Path path;
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawPath(path, Paint()..color = Colors.blue);
  @override
  bool shouldRepaint(_PathPainter oldDelegate) => true;
}

PullRefreshIndicatorState _state(
  Object mode, {
  bool header = true,
  double offset = 100,
  double? visual,
  double velocity = 0,
  AxisDirection axisDirection = AxisDirection.down,
  bool reduced = false,
}) => PullRefreshIndicatorState(
  isHeader: header,
  phase: mode is PullRefreshPhase ? mode : PullRefreshPhase.result,
  result: mode is PullRefreshResult ? mode : PullRefreshResult.none,
  noMore: mode == PullRefreshResult.noMore,
  offset: offset,
  visualOffset: visual,
  triggerDistance: 80,
  velocity: velocity,
  axisDirection: axisDirection,
  disableAnimations: reduced,
);

Future<void> _render(
  WidgetTester tester,
  PullRefreshIndicator indicator,
  PullRefreshIndicatorState state, {
  bool mediaReduced = false,
}) => tester.pumpWidget(
  MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: mediaReduced),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: state.axis == Axis.vertical ? 320 : 100,
          height: state.axis == Axis.vertical ? 100 : 320,
          child: Builder(builder: (context) => indicator.build(context, state)),
        ),
      ),
    ),
  ),
);

T _painter<T extends CustomPainter>(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((widget) => widget.painter)
    .whereType<T>()
    .single;

void main() {
  for (final axis in Axis.values) {
    for (final header in [true, false]) {
      testWidgets(
        'visual release velocity reaches animation state: $axis header=$header',
        (tester) async {
          final start = Completer<void>();
          double? releaseVelocity;
          Widget capture(
            BuildContext context,
            PullRefreshIndicatorState state,
          ) {
            if (state.phase == PullRefreshPhase.ready) {
              releaseVelocity = state.velocity;
            }
            return const SizedBox.expand();
          }

          final indicator = header
              ? PullRefreshHeader(
                  builder: capture,
                  onStart: (_) => start.future,
                )
              : PullRefreshFooter(
                  builder: capture,
                  onStart: (_) => start.future,
                );
          await tester.pumpWidget(
            MaterialApp(
              home: PullRefresh(
                scrollDirection: axis,
                header: indicator,
                footer: indicator,
                onRefresh: header ? () async {} : null,
                onLoad: !header ? () async {} : null,
                child: const SizedBox.expand(),
              ),
            ),
          );
          final gesture = await tester.startGesture(const Offset(400, 300));
          for (var i = 1; i <= 6; i++) {
            final delta = header ? 20.0 : -20.0;
            await gesture.moveBy(
              axis == Axis.vertical ? Offset(0, delta) : Offset(delta, 0),
              timeStamp: Duration(milliseconds: i * 16),
            );
            await tester.pump(const Duration(milliseconds: 16));
          }
          await gesture.up(timeStamp: const Duration(milliseconds: 112));
          await tester.pump();
          expect(releaseVelocity, isNotNull);
          expect(releaseVelocity!.isFinite, isTrue);
          expect(releaseVelocity, greaterThan(0));
          start.complete();
          await tester.pump();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('Bezier hourglass retains original 1200ms easeOut rotation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: BezierHourGlass(color: Colors.white)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final transform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(BezierHourGlass),
        matching: find.byType(Transform),
      ),
    );
    final angle = 8 * 3.141592653589793 * Curves.easeOut.transform(.25);
    expect(transform.transform.storage[0], closeTo(math.cos(angle), .000001));
    expect(transform.transform.storage[1], closeTo(math.sin(angle), .000001));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final header in [true, false]) {
    for (final kind in ['Bezier', 'BezierCircle', 'WaterDropMaterial']) {
      testWidgets(
        '$kind default layout uses the exposed space: header=$header',
        (tester) async {
          final indicator = switch (kind) {
            'Bezier' =>
              header ? const PullBezierHeader() : const PullBezierFooter(),
            'BezierCircle' =>
              header
                  ? const PullBezierCircleHeader()
                  : const PullBezierCircleFooter(),
            _ =>
              header
                  ? const PullWaterDropMaterialHeader()
                  : const PullWaterDropMaterialFooter(),
          };
          const body = ValueKey('native default body');
          await tester.pumpWidget(
            MaterialApp(
              home: PullRefresh(
                header: indicator,
                footer: indicator,
                onRefresh: header ? () async {} : null,
                onLoad: !header ? () async {} : null,
                child: const ColoredBox(
                  key: body,
                  color: Colors.white,
                  child: SizedBox.expand(),
                ),
              ),
            ),
          );
          final original = tester.getRect(find.byKey(body));
          final gesture = await tester.startGesture(const Offset(400, 300));
          await gesture.moveBy(Offset(0, header ? 160 : -160));
          await tester.pump();
          final viewport = tester.widget<IndicatorViewport>(
            find.byType(IndicatorViewport),
          );
          expect(viewport.geometry.position, 0);
          if (kind == 'WaterDropMaterial') {
            expect(indicator.style, PullRefreshStyle.fixed);
            expect(viewport.geometry.extent, 100);
            expect(tester.getRect(find.byKey(body)), original);
          } else {
            expect(indicator.style, PullRefreshStyle.follow);
            final background = tester.widget<BezierBackground>(
              find.byType(BezierBackground),
            );
            expect(
              viewport.geometry.extent,
              closeTo(background.state.visualOffset, .001),
            );
            expect(
              tester.getRect(find.byKey(body)).top - original.top,
              closeTo((header ? 1 : -1) * background.state.visualOffset, .001),
            );
          }
          await gesture.cancel();
          await tester.pumpAndSettle();
          expect(tester.getRect(find.byKey(body)), original);
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'WaterDropMaterial cancelled pull follows the return distance: header=$header',
      (tester) async {
        final indicator = header
            ? const PullWaterDropMaterialHeader()
            : const PullWaterDropMaterialFooter();
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.drag, header: header, offset: 60, visual: 30),
        );
        final initial = _painter<WaterMaterialBezierPainter>(tester).value;
        await _render(
          tester,
          indicator,
          _state(
            PullRefreshPhase.retracting,
            header: header,
            offset: 0,
            visual: 30,
          ),
        );
        expect(_painter<WaterMaterialBezierPainter>(tester).value, initial);
        await _render(
          tester,
          indicator,
          _state(
            PullRefreshPhase.retracting,
            header: header,
            offset: 0,
            visual: 15,
          ),
        );
        expect(_painter<WaterMaterialBezierPainter>(tester).value, initial / 2);
        await _render(
          tester,
          indicator,
          _state(
            PullRefreshPhase.retracting,
            header: header,
            offset: 0,
            visual: 0,
          ),
        );
        expect(_painter<WaterMaterialBezierPainter>(tester).value, 0);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final axis in Axis.values) {
    for (final reverse in [false, true]) {
      for (final rebound in <double?>[null, 70, 130]) {
        test(
          'Bezier geometry equals pinned source: $axis $reverse $rebound',
          () async {
            final size = axis == Axis.vertical
                ? const Size(320, 160)
                : const Size(160, 320);
            final actual = BezierWaveClipper(
              axis: axis,
              reverse: reverse,
              actualTriggerOffset: 100,
              reboundOffset: rebound,
            ).getClip(size);
            final original = ReferenceBezierClipper(
              axis: axis,
              reverse: reverse,
              offset: 160,
              actualTriggerOffset: 100,
              reboundOffset: rebound,
            ).getClip(size);
            expect(
              await _pixels(_PathPainter(actual), size: size),
              await _pixels(_PathPainter(original), size: size),
            );
          },
        );
      }
      test(
        'Bezier fills small pulls without a fictitious wave: $axis $reverse',
        () async {
          final size = axis == Axis.vertical
              ? const Size(320, 40)
              : const Size(40, 320);
          final actual = BezierWaveClipper(
            axis: axis,
            reverse: reverse,
            actualTriggerOffset: 100,
          ).getClip(size);
          final original = ReferenceBezierClipper(
            axis: axis,
            reverse: reverse,
            offset: 40,
            actualTriggerOffset: 100,
          ).getClip(size);
          expect(
            await _pixels(_PathPainter(actual), size: size),
            await _pixels(_PathPainter(original), size: size),
          );
        },
      );
    }
  }
  for (final scale in [0.0, .25, .5, 1.0]) {
    test('Bezier result cutout equals pinned source: $scale', () async {
      const size = Size(320, 100);
      final actual = BezierDisappearClipper(scale: scale).getClip(size);
      final original = ReferenceBezierDisappearClipper(
        axis: Axis.vertical,
        reverse: false,
        offset: 100,
        scale: scale,
      ).getClip(size);
      expect(
        await _pixels(_PathPainter(actual)),
        await _pixels(_PathPainter(original)),
      );
    });
  }
  for (final velocity in [0.0, -500.0, 2500.0, -10000.0]) {
    test(
      'Bezier rebound uses original distance/velocity spring: $velocity',
      () {
        final original = SpringDescription.withDampingRatio(
          mass: 1.6,
          stiffness: 280,
          ratio: velocity.abs() > 2000
              ? (.30 + (velocity.abs() - 2000) / 10000 * .18).clamp(.30, .58)
              : .30,
        );
        final actual = bezierSpring(160, 100, velocity);
        final a = SpringSimulation(actual, 160, 100, velocity);
        final b = SpringSimulation(original, 160, 100, velocity);
        for (final time in [0.0, .1, .2, .5, 1.0]) {
          expect(a.x(time), closeTo(b.x(time), .000001));
        }
      },
    );
  }
  for (final center in [50.0, 100.0, 120.0]) {
    test('BezierCircle ball intersects original wave: $center', () async {
      expect(
        await _pixels(
          BezierBallPainter(
            color: Colors.white,
            ballCenterY: center,
            reboundOffset: 130,
          ),
        ),
        await _pixels(
          ReferenceBallPainter(
            color: Colors.white,
            ballCenterY: center,
            reboundOffset: 130,
          ),
        ),
      );
    });
  }
  for (final scale in [.1, .5, 1.0]) {
    test('BezierCircle tail equals original deformation: $scale', () async {
      expect(
        await _pixels(
          BezierBallTailPainter(
            color: Colors.white,
            ballCenterY: 50,
            scale: scale,
            reboundOffset: 120,
          ),
        ),
        await _pixels(
          ReferenceBallTailPainter(
            color: Colors.white,
            ballCenterY: 50,
            scale: scale,
            reboundOffset: 120,
          ),
        ),
      );
    });
  }
  for (final center in [85.0, 100.0, 110.0, 125.0]) {
    test('BezierCircle drop equals original deformation: $center', () async {
      expect(
        await _pixels(
          BezierBallDropPainter(color: Colors.white, ballCenterY: center),
        ),
        await _pixels(
          ReferenceBallDropPainter(color: Colors.white, ballCenterY: center),
        ),
      );
    });
  }
  test('BezierCircle degenerate drop has no invalid geometry', () async {
    for (final center in [132.0, 148.0]) {
      final pixels = await _pixels(
        BezierBallDropPainter(color: Colors.white, ballCenterY: center),
      );
      expect(pixels.every((value) => value == 0), isTrue);
    }
  });
  for (final value in [.1, .5, .75, 1.0, 1.01, 1.25, 1.5]) {
    testWidgets('WaterDropMaterial curve equals pinned source: $value', (
      tester,
    ) async {
      final controller = AnimationController(
        vsync: tester,
        upperBound: 1.5,
        value: value,
      );
      expect(
        await tester.runAsync(
          () => _pixels(
            WaterMaterialBezierPainter(value: value, color: Colors.blue),
          ),
        ),
        await tester.runAsync(
          () => _pixels(
            ReferenceWaterBezierPainter(
              listener: controller,
              color: Colors.blue,
            ),
          ),
        ),
      );
      controller.dispose();
    });
  }
  for (final slide in [.1, .5, .75, .9, 1.0]) {
    test('WaterDropMaterial tether equals pinned source: $slide', () async {
      expect(
        await _pixels(
          WaterMaterialTetherPainter(
            slide: slide,
            ratio: .75,
            color: Colors.blue,
          ),
        ),
        await _pixels(
          ReferenceWaterPainter(
            listener: AlwaysStoppedAnimation(Offset(0, slide)),
            ratio: .75,
            color: Colors.blue,
          ),
        ),
      );
    });
  }
  for (final header in [true, false]) {
    testWidgets(
      'Bezier seven balls merge into original hourglass: header=$header',
      (tester) async {
        final indicator = header
            ? const PullBezierHeader()
            : const PullBezierFooter();
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.drag, header: header, offset: 50),
        );
        final balls = tester
            .widgetList<Opacity>(find.byType(Opacity))
            .where((widget) => widget.child is SizedBox)
            .toList();
        expect(balls, hasLength(7));
        expect(balls[3].opacity, .5);
        expect(balls[0].opacity, closeTo(.1, .00001));
        expect(find.byType(BezierHourGlass), findsNothing);
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.ready, header: header),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(BezierHourGlass), findsOneWidget);
        final scale = tester.widget<Transform>(
          find
              .ancestor(
                of: find.byType(BezierHourGlass),
                matching: find.byType(Transform),
              )
              .first,
        );
        expect(scale.transform.storage[0], closeTo(.5, .001));
        await tester.pump(const Duration(milliseconds: 150));
        await _render(
          tester,
          indicator,
          _state(PullRefreshResult.success, header: header),
        );
        await tester.pump(const Duration(milliseconds: 150));
        final clip = tester
            .widgetList<ClipPath>(find.byType(ClipPath))
            .map((widget) => widget.clipper)
            .whereType<BezierDisappearClipper>()
            .single;
        expect(clip.scale, closeTo(.5, .001));
        expect(find.byType(BezierHourGlass), findsNothing);
        expect(find.text(header ? '刷新成功' : '加载成功'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
    testWidgets(
      'BezierCircle enters 300ms, expands 500ms, drops 300ms: header=$header',
      (tester) async {
        final indicator = header
            ? const PullBezierCircleHeader()
            : const PullBezierCircleFooter();
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.armed, header: header),
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.painter is BezierBallPainter,
          ),
          findsNothing,
        );
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.processing, header: header),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(
          _painter<BezierBallPainter>(tester).ballCenterY,
          closeTo(99, .001),
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await tester.pump(const Duration(milliseconds: 150));
        expect(_painter<BezierBallPainter>(tester).ballCenterY, 50);
        await tester.pump(const Duration(milliseconds: 1));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await _render(
          tester,
          indicator,
          _state(PullRefreshResult.success, header: header),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          tester.getSize(find.byType(CircularProgressIndicator)),
          const Size(44, 44),
        );
        expect(
          tester
              .widget<Opacity>(
                find
                    .ancestor(
                      of: find.byType(CircularProgressIndicator),
                      matching: find.byType(Opacity),
                    )
                    .first,
              )
              .opacity,
          .5,
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await tester.pump(const Duration(milliseconds: 150));
        expect(
          _painter<BezierBallDropPainter>(tester).ballCenterY,
          closeTo(99, .001),
        );
        await tester.pump(const Duration(milliseconds: 151));
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint &&
                widget.painter is BezierBallDropPainter,
          ),
          findsNothing,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
    testWidgets(
      'WaterDropMaterial pull, 550ms tether, 300ms shrink: header=$header',
      (tester) async {
        final indicator = header
            ? const PullWaterDropMaterialHeader()
            : const PullWaterDropMaterialFooter();
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.drag, header: header, offset: 39),
        );
        final discScale = find.ancestor(
          of: find.byType(RefreshProgressIndicator),
          matching: find.byType(ScaleTransition),
        );
        expect(tester.widget<ScaleTransition>(discScale).scale.value, 0);
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.armed, header: header, offset: 80),
        );
        expect(_painter<WaterMaterialBezierPainter>(tester).value, 1);
        expect(tester.widget<ScaleTransition>(discScale).scale.value, 1);
        expect(
          tester
              .widget<RefreshProgressIndicator>(
                find.byType(RefreshProgressIndicator),
              )
              .value,
          1,
        );
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.ready, header: header),
        );
        await tester.pump(const Duration(milliseconds: 275));
        expect(
          _painter<WaterMaterialBezierPainter>(tester).value,
          closeTo(1.01 + .49 * Curves.bounceOut.transform(.5), .001),
        );
        expect(
          _painter<WaterMaterialTetherPainter>(tester).slide,
          closeTo(-.5 + 2 * (.3 + .45 * Curves.bounceOut.transform(.5)), .001),
        );
        expect(
          tester
              .widget<RefreshProgressIndicator>(
                find.byType(RefreshProgressIndicator),
              )
              .value,
          isNull,
        );
        await tester.pump(const Duration(milliseconds: 276));
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint &&
                widget.painter is WaterMaterialTetherPainter,
          ),
          findsNothing,
        );
        await _render(
          tester,
          indicator,
          _state(PullRefreshPhase.processing, header: header),
        );
        await _render(
          tester,
          indicator,
          _state(PullRefreshResult.success, header: header),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(
          tester.widget<ScaleTransition>(discScale).scale.value,
          closeTo(.5, .001),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.widget<ScaleTransition>(discScale).scale.value, 0);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final header in [true, false]) {
    for (final mediaReduced in [true, false]) {
      for (final indicator in <PullRefreshIndicator>[
        header ? const PullBezierHeader() : const PullBezierFooter(),
        header
            ? const PullBezierCircleHeader()
            : const PullBezierCircleFooter(),
        header
            ? const PullWaterDropMaterialHeader()
            : const PullWaterDropMaterialFooter(),
      ]) {
        testWidgets(
          '${indicator.runtimeType} reduced motion and interrupted disposal: media=$mediaReduced',
          (tester) async {
            for (final mode in [
              PullRefreshPhase.drag,
              PullRefreshPhase.ready,
              PullRefreshPhase.processing,
              PullRefreshResult.failure,
              PullRefreshPhase.drag,
            ]) {
              await _render(
                tester,
                indicator,
                _state(mode, header: header, reduced: !mediaReduced),
                mediaReduced: mediaReduced,
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            await _render(
              tester,
              indicator,
              _state(PullRefreshPhase.ready, header: header),
            );
            await tester.pump(const Duration(milliseconds: 10));
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
  for (final header in [true, false]) {
    for (final circle in [true, false]) {
      testWidgets(
        'native animation waits keep task locked: header=$header circle=$circle',
        (tester) async {
          final task = Completer<void>();
          var calls = 0;
          final indicator = circle
              ? (header
                    ? const PullBezierCircleHeader()
                    : const PullBezierCircleFooter())
              : (header
                    ? const PullWaterDropMaterialHeader()
                    : const PullWaterDropMaterialFooter());
          await tester.pumpWidget(
            MaterialApp(
              home: SizedBox.expand(
                child: PullRefresh(
                  header: indicator,
                  footer: indicator,
                  onRefresh: header
                      ? () {
                          calls++;
                          return task.future;
                        }
                      : null,
                  onLoad: !header
                      ? () {
                          calls++;
                          return task.future;
                        }
                      : null,
                  child: const ColoredBox(color: Colors.white),
                ),
              ),
            ),
          );
          final gesture = await tester.startGesture(const Offset(400, 300));
          await gesture.moveBy(Offset(0, header ? 160 : -160));
          await tester.pump();
          await gesture.up();
          await tester.pump();
          await tester.pump();
          if (!circle) {
            await tester.pump(const Duration(milliseconds: 549));
            expect(calls, 0);
            await tester.pump(const Duration(milliseconds: 1));
            await tester.pump();
          }
          expect(calls, 1);
          task.complete();
          await tester.pump();
          await tester.pump();
          final end = circle ? 800 : 300;
          await tester.pump(Duration(milliseconds: end - 1));
          final retry = await tester.startGesture(const Offset(400, 300));
          await retry.moveBy(Offset(0, header ? 160 : -160));
          await retry.up();
          await tester.pump();
          expect(calls, 1);
          await tester.pump(const Duration(milliseconds: 1));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
