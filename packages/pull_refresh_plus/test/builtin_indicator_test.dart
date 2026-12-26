import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart'
    show Colors, Icons, MaterialApp, RefreshProgressIndicator, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/delivery_indicator.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/water_drop_indicator.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/water_drop_painter.dart';

const _body = ValueKey('builtin body');
const _content = ValueKey('builtin content');
final _indicators =
    <(String, PullRefreshIndicator Function(PullRefreshStyle, bool))>[
      (
        'Classic',
        (style, header) => header
            ? PullClassicHeader(style: style)
            : PullClassicFooter(style: style),
      ),
      (
        'Material',
        (style, header) => header
            ? PullMaterialHeader(style: style)
            : PullMaterialFooter(style: style),
      ),
      (
        'Cupertino',
        (style, header) => header
            ? PullCupertinoHeader(style: style)
            : PullCupertinoFooter(style: style),
      ),
      (
        'Bezier',
        (style, header) => header
            ? PullBezierHeader(style: style)
            : PullBezierFooter(style: style),
      ),
      (
        'BezierCircle',
        (style, header) => header
            ? PullBezierCircleHeader(style: style)
            : PullBezierCircleFooter(style: style),
      ),
      (
        'WaterDrop',
        (style, header) => header
            ? PullWaterDropHeader(style: style)
            : PullWaterDropFooter(style: style),
      ),
      (
        'WaterDropMaterial',
        (style, header) => header
            ? PullWaterDropMaterialHeader(style: style)
            : PullWaterDropMaterialFooter(style: style),
      ),
      (
        'Phoenix',
        (style, header) => header
            ? PullPhoenixHeader(style: style)
            : PullPhoenixFooter(style: style),
      ),
      (
        'Taurus',
        (style, header) => header
            ? PullTaurusHeader(style: style)
            : PullTaurusFooter(style: style),
      ),
      (
        'Delivery',
        (style, header) => header
            ? PullDeliveryHeader(style: style)
            : PullDeliveryFooter(style: style),
      ),
    ];

void _expectNoFade(Finder root) {
  for (final type in [AnimatedOpacity, FadeTransition, AnimatedSwitcher]) {
    final fades = find.descendant(of: root, matching: find.byType(type));
    for (final element in fades.evaluate()) {
      var ownedByWaterDrop = false;
      var ownedByDelivery = false;
      element.visitAncestorElements((ancestor) {
        if (ancestor.widget is WaterDropIndicatorView) {
          ownedByWaterDrop = true;
          return false;
        }
        if (ancestor.widget is DeliveryIndicatorView) {
          ownedByDelivery = true;
          return false;
        }
        return true;
      });
      expect(
        (type == FadeTransition && ownedByWaterDrop) ||
            ((type == AnimatedOpacity || type == FadeTransition) &&
                ownedByDelivery),
        isTrue,
      );
    }
  }
}

Future<void> _render(
  WidgetTester tester,
  PullRefreshIndicator indicator,
  PullRefreshIndicatorState state, {
  bool disableAnimations = false,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Center(
          child: SizedBox(
            key: _content,
            width: state.axis == Axis.horizontal ? indicator.extent : 320,
            height: state.axis == Axis.horizontal ? 320 : indicator.extent,
            child: Builder(
              builder: (context) => indicator.build(context, state),
            ),
          ),
        ),
      ),
    ),
  ),
);

PullRefreshIndicatorState _state(
  bool isHeader,
  Object mode, {
  AxisDirection axisDirection = AxisDirection.down,
}) => PullRefreshIndicatorState(
  isHeader: isHeader,
  axisDirection: axisDirection,
  phase: mode is PullRefreshPhase ? mode : PullRefreshPhase.result,
  result: mode is PullRefreshResult ? mode : PullRefreshResult.none,
  noMore: mode == PullRefreshResult.noMore,
  offset: mode == PullRefreshPhase.idle
      ? 0
      : mode == PullRefreshPhase.drag
      ? 40
      : 80,
  triggerDistance: 80,
);

void main() {
  for (final header in [true, false]) {
    testWidgets(
      'Classic follows EasyRefresh negative half-turn over 200ms: header=$header',
      (tester) async {
        final indicator = header
            ? const PullClassicHeader()
            : const PullClassicFooter();
        await _render(tester, indicator, _state(header, PullRefreshPhase.drag));
        await _render(
          tester,
          indicator,
          _state(header, PullRefreshPhase.armed),
        );
        await tester.pump(const Duration(milliseconds: 100));
        final rotation = find.descendant(
          of: find.byType(AnimatedRotation),
          matching: find.byType(RotationTransition),
        );
        expect(
          tester.widget<RotationTransition>(rotation).turns.value,
          closeTo(-.25, .001),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.widget<RotationTransition>(rotation).turns.value, -.5);
        await _render(tester, indicator, _state(header, PullRefreshPhase.drag));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester.widget<RotationTransition>(rotation).turns.value,
          closeTo(-.25, .001),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.widget<RotationTransition>(rotation).turns.value, 0);
      },
    );
  }

  for (final (name, create) in _indicators) {
    final showsResultText = name == 'Classic' || name == 'WaterDrop';
    for (final isHeader in [true, false]) {
      for (final disableAnimations in [false, true]) {
        testWidgets(
          '$name renders phases and results: header=$isHeader reduced=$disableAnimations',
          (tester) async {
            final indicator = create(PullRefreshStyle.follow, isHeader);
            expect(
              indicator,
              isHeader ? isA<PullRefreshHeader>() : isA<PullRefreshFooter>(),
            );
            for (final mode in <Object>[
              PullRefreshPhase.idle,
              PullRefreshPhase.drag,
              PullRefreshPhase.armed,
              PullRefreshPhase.ready,
              PullRefreshPhase.processing,
              PullRefreshResult.success,
              PullRefreshResult.failure,
              PullRefreshResult.noMore,
            ]) {
              await _render(
                tester,
                indicator,
                _state(isHeader, mode),
                disableAnimations: disableAnimations,
              );
              await tester.pump(const Duration(milliseconds: 450));
              _expectNoFade(find.byKey(_content));
              expect(tester.takeException(), isNull);
              if (name == 'WaterDropMaterial' &&
                  mode == PullRefreshResult.success) {
                expect(
                  tester
                      .widget<ScaleTransition>(
                        find
                            .ancestor(
                              of: find.byType(RefreshProgressIndicator),
                              matching: find.byType(ScaleTransition),
                            )
                            .first,
                      )
                      .scale
                      .value,
                  0,
                );
              }
              if (mode == PullRefreshResult.success ||
                  mode == PullRefreshResult.failure ||
                  mode == PullRefreshResult.noMore) {
                expect(
                  find.text(_state(isHeader, mode).label),
                  showsResultText ? findsOneWidget : findsNothing,
                );
                expect(
                  find.bySemanticsLabel(_state(isHeader, mode).label),
                  findsWidgets,
                );
                if (name == 'Material') {
                  if (mode != PullRefreshResult.noMore) {
                    expect(
                      tester
                          .widget<AnimatedScale>(
                            find
                                .ancestor(
                                  of: find.byType(RefreshProgressIndicator),
                                  matching: find.byType(AnimatedScale),
                                )
                                .first,
                          )
                          .scale,
                      0,
                    );
                  }
                }
              }
            }
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          },
        );
      }
      for (final style in PullRefreshStyle.values) {
        testWidgets(
          '$name refresh/load preserves layout: header=$isHeader $style',
          (tester) async {
            final task = Completer<void>();
            var calls = 0;
            Future<void> run() {
              calls++;
              return task.future;
            }

            final indicator = create(style, isHeader);
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: PullRefresh(
                    header: indicator,
                    footer: indicator,
                    onRefresh: isHeader ? run : null,
                    onLoad: isHeader ? null : run,
                    child: const ColoredBox(
                      key: _body,
                      color: Colors.white,
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            );
            final original = tester.getRect(find.byKey(_body));
            final gesture = await tester.startGesture(const Offset(400, 300));
            await gesture.moveBy(Offset(0, isHeader ? 150 : -150));
            await tester.pump();
            _expectNoFade(find.byType(PullRefresh));
            final pulled = tester.getRect(find.byKey(_body));
            if (style == PullRefreshStyle.fixed) {
              expect(pulled, original);
            } else {
              expect(
                isHeader ? pulled.top : -pulled.top,
                greaterThan(isHeader ? original.top : -original.top),
              );
            }
            await gesture.up();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 600));
            expect(calls, 1);
            task.complete();
            await tester.pump();
            await tester.pump();
            expect(
              find.text(isHeader ? '刷新成功' : '加载成功'),
              showsResultText ? findsOneWidget : findsNothing,
            );
            _expectNoFade(find.byType(PullRefresh));
            await tester.pump(
              indicator.completeDuration + const Duration(milliseconds: 50),
            );
            await tester.pumpAndSettle();
            expect(tester.getRect(find.byKey(_body)), original);
            expect(find.text(isHeader ? '刷新成功' : '加载成功'), findsNothing);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final (name, create) in _indicators) {
    if (['Phoenix', 'Taurus', 'Delivery'].contains(name)) continue;
    for (final header in [true, false]) {
      testWidgets('$name fits horizontal edges in all modes: header=$header', (
        tester,
      ) async {
        for (final axisDirection in [AxisDirection.right, AxisDirection.left]) {
          for (final mode in <Object>[
            PullRefreshPhase.idle,
            PullRefreshPhase.drag,
            PullRefreshPhase.armed,
            PullRefreshPhase.ready,
            PullRefreshPhase.processing,
            PullRefreshResult.success,
            PullRefreshResult.failure,
            PullRefreshResult.noMore,
          ]) {
            await _render(
              tester,
              create(PullRefreshStyle.follow, header),
              _state(header, mode, axisDirection: axisDirection),
            );
            await tester.pump(const Duration(milliseconds: 450));
            expect(tester.takeException(), isNull);
            expect(
              tester.getRect(find.byKey(_content)).width,
              create(PullRefreshStyle.follow, header).extent,
            );
            _expectNoFade(find.byKey(_content));
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets(
    'Classic arrow rotates at threshold; Cupertino reveals ticks; Material reveals arc',
    (tester) async {
      await _render(
        tester,
        const PullClassicHeader(),
        _state(true, PullRefreshPhase.drag),
      );
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0,
      );
      await _render(
        tester,
        const PullClassicHeader(),
        _state(true, PullRefreshPhase.armed),
      );
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        -.5,
      );
      await _render(
        tester,
        const PullMaterialHeader(),
        _state(true, PullRefreshPhase.drag),
      );
      expect(
        tester
            .widget<RefreshProgressIndicator>(
              find.byType(RefreshProgressIndicator),
            )
            .value,
        .25,
      );
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
      await _render(
        tester,
        const PullMaterialHeader(),
        _state(true, PullRefreshPhase.processing),
      );
      expect(
        tester
            .widget<RefreshProgressIndicator>(
              find.byType(RefreshProgressIndicator),
            )
            .value,
        isNull,
      );
      await _render(
        tester,
        const PullCupertinoHeader(),
        _state(true, PullRefreshPhase.drag),
      );
      expect(
        tester
            .widget<CupertinoActivityIndicator>(
              find.byType(CupertinoActivityIndicator),
            )
            .progress,
        .5,
      );
      await _render(
        tester,
        const PullCupertinoHeader(),
        _state(true, PullRefreshPhase.processing),
        disableAnimations: true,
      );
      expect(
        tester
            .widget<CupertinoActivityIndicator>(
              find.byType(CupertinoActivityIndicator),
            )
            .animating,
        isFalse,
      );
    },
  );

  testWidgets('concrete roles own arrow and Material edge direction', (
    tester,
  ) async {
    await _render(
      tester,
      const PullClassicFooter(),
      _state(false, PullRefreshPhase.drag),
    );
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsNothing);
    await _render(
      tester,
      const PullMaterialHeader(),
      _state(true, PullRefreshPhase.armed),
    );
    final headerInset =
        tester.getTopLeft(find.byType(RefreshProgressIndicator)).dy -
        tester.getTopLeft(find.byKey(_content)).dy;
    await _render(
      tester,
      const PullMaterialFooter(),
      _state(false, PullRefreshPhase.armed),
    );
    final footerInset =
        tester.getBottomRight(find.byKey(_content)).dy -
        tester.getBottomRight(find.byType(RefreshProgressIndicator)).dy;
    expect(headerInset, closeTo(40, .001));
    expect(footerInset, closeTo(headerInset, .001));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final painter in ['drop']) {
    test('$painter stretches with progress and mirrors its footer', () async {
      Future<List<int>> pixels(bool isHeader, double progress) async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        const size = Size(120, 72);
        WaterDropPainter(
          direction: isHeader ? 1 : -1,
          stretch: progress * 50,
          color: Colors.blue,
        ).paint(canvas, size);
        final picture = recorder.endRecording();
        final image = await picture.toImage(120, 72);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final result = data!.buffer.asUint8List().toList();
        image.dispose();
        picture.dispose();
        return result;
      }

      final header = await pixels(true, 1);
      final footer = await pixels(false, 1);
      for (final x in [5, 40, 60, 115]) {
        for (final y in [5, 20, 40, 60, 66]) {
          expect(
            header.sublist((y * 120 + x) * 4, (y * 120 + x) * 4 + 4),
            footer.sublist(
              ((71 - y) * 120 + x) * 4,
              ((71 - y) * 120 + x) * 4 + 4,
            ),
          );
        }
      }
      final idle = await pixels(true, 0);
      final point = (55 * 120 + 60) * 4 + 3;
      expect(idle[point], 0);
      expect(header[point], greaterThan(0));
    });
  }
}
