import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    show CircularProgressIndicator, Colors, Icons, MaterialApp, ThemeData;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/water_drop_indicator.dart';
import 'package:pull_refresh_plus/src/indicator/indicators/water_drop_painter.dart';

import 'reference/smart_water_drop_painter.dart';

PullRefreshIndicatorState _state(
  Object mode, {
  double visual = 80,
  double release = 80,
  bool reduced = false,
}) => PullRefreshIndicatorState(
  isHeader: true,
  phase: mode is PullRefreshPhase ? mode : PullRefreshPhase.result,
  result: mode is PullRefreshResult ? mode : PullRefreshResult.none,
  noMore: mode == PullRefreshResult.noMore,
  offset: 60,
  visualOffset: visual,
  releaseOffset: release,
  triggerDistance: 80,
  disableAnimations: reduced,
);

Future<void> _render(
  WidgetTester tester,
  PullRefreshIndicatorState state, {
  bool mediaReduced = false,
}) => tester.pumpWidget(
  MaterialApp(
    theme: ThemeData(platform: TargetPlatform.fuchsia),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: mediaReduced),
      child: Center(
        child: SizedBox(
          width: 320,
          height: 60,
          child: Builder(
            builder: (context) =>
                const PullWaterDropHeader().build(context, state),
          ),
        ),
      ),
    ),
  ),
);

WaterDropPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((widget) => widget.painter)
    .whereType<WaterDropPainter>()
    .single;

Future<List<int>> _pixels(CustomPainter painter) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), const Size(320, 60));
  final picture = recorder.endRecording();
  final image = await picture.toImage(320, 60);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final result = bytes!.buffer.asUint8List().toList();
  image.dispose();
  picture.dispose();
  return result;
}

void main() {
  test('native defaults and proportional contraction', () {
    for (final indicator in [
      const PullWaterDropHeader(),
      const PullWaterDropFooter(),
    ]) {
      expect(indicator.extent, 60);
      expect(indicator.style, PullRefreshStyle.unFollow);
      expect(indicator.completeDuration, const Duration(milliseconds: 600));
    }
    expect(waterDropStretch(40), 0);
    expect(waterDropStretch(80), 36);
    expect(waterDropStretch(120), 50);
    expect(waterDropContractDuration(44), Duration.zero);
    expect(waterDropContractDuration(80), const Duration(milliseconds: 288));
    expect(waterDropContractDuration(120), const Duration(milliseconds: 400));
  });

  for (final stretch in [0.0, 10.0, 25.0, 36.0, 50.0]) {
    test('native water geometry at stretch=$stretch', () async {
      final expected = await _pixels(
        ReferenceQqPainter(
          color: Colors.grey,
          listener: AlwaysStoppedAnimation(stretch),
        ),
      );
      expect(
        await _pixels(WaterDropPainter(color: Colors.grey, stretch: stretch)),
        expected,
      );
    });
  }

  for (final release in [80.0, 94.0]) {
    testWidgets('release=$release contracts from the captured distance', (
      tester,
    ) async {
      await _render(tester, _state(PullRefreshPhase.armed, visual: release));
      expect(_painter(tester).stretch, release - 44);
      expect(_painter(tester).color, Colors.grey);
      final icon = tester.widget<Icon>(find.byIcon(Icons.autorenew));
      expect(icon.size, 15);
      expect(icon.color, Colors.white);
      await _render(
        tester,
        _state(PullRefreshPhase.ready, visual: 60, release: release),
      );
      await tester.pump();
      final half = waterDropContractDuration(release) ~/ 2;
      await tester.pump(half);
      expect(_painter(tester).stretch, closeTo((release - 44) / 2, .001));
      expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition))
            .opacity
            .value,
        closeTo(1 - half.inMicroseconds / 400000, .001),
      );
      // A settling frame must not restart the contraction.
      await _render(
        tester,
        _state(PullRefreshPhase.ready, visual: 62, release: release),
      );
      await tester.pump(half);
      expect(_painter(tester).stretch, closeTo(0, .001));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await _render(tester, _state(PullRefreshPhase.processing));
      expect(find.byType(FadeTransition), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('native 25px progress uses $platform, independent of theme', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await _render(tester, _state(PullRefreshPhase.processing));
      final progress = platform == TargetPlatform.iOS
          ? find.byType(CupertinoActivityIndicator)
          : find.byType(CircularProgressIndicator);
      expect(tester.getSize(progress), const Size(25, 25));
      if (platform == TargetPlatform.android) {
        expect(
          tester.widget<CircularProgressIndicator>(progress).strokeWidth,
          2,
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final mode in [PullRefreshResult.success, PullRefreshResult.failure]) {
    testWidgets('native result row: $mode', (tester) async {
      await _render(tester, _state(mode));
      final icon = find.byIcon(
        mode == PullRefreshResult.success ? Icons.done : Icons.close,
      );
      expect(tester.widget<Icon>(icon).color, Colors.grey);
      expect(tester.getSize(icon), const Size(24, 24));
      final text = find.text(_state(mode).label);
      expect(tester.getTopLeft(text).dx - tester.getTopRight(icon).dx, 15);
      expect(find.byType(FadeTransition), findsNothing);
    });
  }

  testWidgets('cancel follows visual distance and resets its own opacity', (
    tester,
  ) async {
    await _render(tester, _state(PullRefreshPhase.drag, visual: 90));
    expect(_painter(tester).stretch, 46);
    await _render(tester, _state(PullRefreshPhase.retracting, visual: 64));
    expect(_painter(tester).stretch, 20);
    expect(
      tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value,
      1,
    );
  });

  for (final mediaReduced in [false, true]) {
    testWidgets(
      'reduced motion has no contraction ticker: media=$mediaReduced',
      (tester) async {
        await _render(
          tester,
          _state(PullRefreshPhase.ready, reduced: !mediaReduced),
          mediaReduced: mediaReduced,
        );
        expect(_painter(tester).stretch, 0);
        await tester.pumpAndSettle();
        await _render(
          tester,
          _state(PullRefreshPhase.processing, reduced: !mediaReduced),
          mediaReduced: mediaReduced,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('task waits for native contraction and locks the 600ms result', (
    tester,
  ) async {
    final task = Completer<void>();
    var calls = 0;
    PullRefreshIndicatorState? start;
    await tester.pumpWidget(
      MaterialApp(
        home: PullRefresh(
          header: PullWaterDropHeader(
            onStart: (state) {
              start = state;
            },
          ),
          onRefresh: () {
            calls++;
            return task.future;
          },
          child: const SizedBox.expand(),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(0, 150));
    await tester.pump();
    final before = _painter(tester).stretch;
    await gesture.up();
    await tester.pump();
    await tester.pump();
    expect(start, isNotNull);
    expect(waterDropStretch(start!.releaseOffset), closeTo(before, .001));
    final duration = waterDropContractDuration(start!.releaseOffset);
    await tester.pump(duration - const Duration(milliseconds: 1));
    expect(calls, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, 1);
    task.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('刷新成功'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 599));
    expect(find.text('刷新成功'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('刷新成功'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposing during contraction does not run the task', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: PullRefresh(
          header: const PullWaterDropHeader(),
          onRefresh: () async {
            calls++;
          },
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.drag(find.byType(PullRefresh), const Offset(0, 150));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'release distance remains stable as the visual distance settles',
    (tester) async {
      final start = Completer<void>();
      final frames = <PullRefreshIndicatorState>[];
      await tester.pumpWidget(
        MaterialApp(
          home: PullRefresh(
            header: TestHeader(
              extent: 60,
              onStart: (_) => start.future,
              builder: (context, state) {
                if (state.phase == PullRefreshPhase.ready) frames.add(state);
                return const SizedBox.expand();
              },
            ),
            onRefresh: () async {},
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.drag(find.byType(PullRefresh), const Offset(0, 180));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(frames.length, greaterThan(1));
      expect(frames.map((state) => state.releaseOffset).toSet().length, 1);
      expect(
        frames.map((state) => state.visualOffset).toSet().length,
        greaterThan(1),
      );
      expect(frames.first.releaseOffset, greaterThan(60));
      start.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
