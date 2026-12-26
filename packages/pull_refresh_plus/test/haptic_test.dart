import 'package:flutter/material.dart' show MaterialApp, Scaffold;
import 'package:flutter/services.dart' show MethodCall, SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';
import 'support/test_indicators.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Widget _appearance(BuildContext context, PullRefreshIndicatorState state) =>
    Text(state.label);

PullRefreshHeader _header({
  PullRefreshHaptic haptic = PullRefreshHaptic.none,
  bool triggerWhenReach = false,
}) => TestHeader(
  haptic: haptic,
  triggerWhenReach: triggerWhenReach,
  builder: _appearance,
);

PullRefreshFooter _footer({
  PullRefreshHaptic haptic = PullRefreshHaptic.none,
  bool triggerWhenReach = false,
}) => TestFooter(
  haptic: haptic,
  triggerWhenReach: triggerWhenReach,
  builder: _appearance,
);

void main() {
  late List<MethodCall> haptics;

  setUp(() {
    haptics = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method.startsWith('HapticFeedback')) haptics.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<TestGesture> dragUp(WidgetTester tester, double distance) async {
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(Offset(0, distance));
    await tester.pump();
    return gesture;
  }

  testWidgets('default haptic is none', (tester) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefresh(
        header: _header(),
        onRefresh: () {
          refreshes++;
          return PullRefreshResult.success;
        },
        child: const SizedBox.expand(),
      ),
    );
    final gesture = await dragUp(tester, 150);
    expect(haptics, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(haptics, isEmpty);
  });

  for (final entry in <PullRefreshHaptic, String?>{
    PullRefreshHaptic.selectionClick: 'HapticFeedbackType.selectionClick',
    PullRefreshHaptic.lightImpact: 'HapticFeedbackType.lightImpact',
    PullRefreshHaptic.mediumImpact: 'HapticFeedbackType.mediumImpact',
    PullRefreshHaptic.heavyImpact: 'HapticFeedbackType.heavyImpact',
    PullRefreshHaptic.vibrate: null,
  }.entries) {
    testWidgets('haptic ${entry.key.name} fires once at threshold', (
      tester,
    ) async {
      await _mount(
        tester,
        PullRefresh(
          header: _header(haptic: entry.key),
          onRefresh: () => PullRefreshResult.success,
          child: const SizedBox.expand(),
        ),
      );
      final gesture = await tester.startGesture(const Offset(400, 300));
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      expect(haptics, isEmpty);
      await gesture.moveBy(const Offset(0, 50));
      await tester.pump();
      expect(haptics, hasLength(1));
      expect(haptics.single.method, 'HapticFeedback.vibrate');
      expect(haptics.single.arguments, entry.value);
      await gesture.moveBy(const Offset(0, 50));
      await tester.pump();
      expect(haptics, hasLength(1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(haptics, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('re-crossing the threshold fires again', (tester) async {
    await _mount(
      tester,
      PullRefresh(
        header: _header(haptic: PullRefreshHaptic.mediumImpact),
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(0, 110));
    await tester.pump();
    expect(haptics, hasLength(1));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(haptics, hasLength(1));
    await gesture.moveBy(const Offset(0, 31));
    await tester.pump();
    expect(haptics, hasLength(2));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(haptics, hasLength(2));
  });

  testWidgets('triggerWhenReach fires haptic as the task starts', (
    tester,
  ) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefresh(
        header: _header(
          haptic: PullRefreshHaptic.heavyImpact,
          triggerWhenReach: true,
        ),
        onRefresh: () {
          refreshes++;
          return PullRefreshResult.success;
        },
        child: const SizedBox.expand(),
      ),
    );
    final gesture = await dragUp(tester, 110);
    expect(refreshes, 1);
    expect(haptics, hasLength(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(haptics, hasLength(1));
  });

  testWidgets('header and footer use independent haptic settings', (
    tester,
  ) async {
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        header: _header(haptic: PullRefreshHaptic.mediumImpact),
        footer: _footer(haptic: PullRefreshHaptic.lightImpact),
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
    final down = await dragUp(tester, 110);
    await down.up();
    await tester.pumpAndSettle();
    final up = await dragUp(tester, -110);
    await up.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(loads, 1);
    expect(haptics.map((call) => call.arguments), [
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.lightImpact',
    ]);
  });

  testWidgets('disabled loading edge does not vibrate', (tester) async {
    for (final hasMore in [false, true]) {
      haptics.clear();
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          hasMore: hasMore,
          header: _header(haptic: PullRefreshHaptic.mediumImpact),
          footer: _footer(haptic: PullRefreshHaptic.lightImpact),
          onLoad: () => PullRefreshResult.noMore,
          child: const SizedBox.expand(),
        ),
      );
      if (!hasMore) {
        final disabled = await dragUp(tester, -110);
        await disabled.up();
        await tester.pumpAndSettle();
        expect(haptics, isEmpty);
        continue;
      }
      final first = await dragUp(tester, -110);
      await first.up();
      await tester.pumpAndSettle();
      expect(haptics, hasLength(1));
      final locked = await dragUp(tester, -110);
      expect(haptics, hasLength(1));
      await locked.up();
      await tester.pumpAndSettle();
      expect(controller.footerState!.noMore, isTrue);
    }
  });

  testWidgets('edges without callbacks do not vibrate', (tester) async {
    await _mount(
      tester,
      PullRefresh(
        header: _header(haptic: PullRefreshHaptic.mediumImpact),
        footer: _footer(haptic: PullRefreshHaptic.lightImpact),
        child: const SizedBox.expand(),
      ),
    );
    for (final distance in [110.0, -110.0]) {
      final gesture = await dragUp(tester, distance);
      await gesture.up();
      await tester.pumpAndSettle();
    }
    expect(haptics, isEmpty);
  });

  testWidgets('programmatic, initial and automatic tasks do not vibrate', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        initialRefresh: true,
        autoLoadDistance: 60,
        header: _header(haptic: PullRefreshHaptic.mediumImpact),
        footer: _footer(haptic: PullRefreshHaptic.lightImpact),
        onRefresh: () => PullRefreshResult.success,
        onLoad: () => PullRefreshResult.success,
        child: ListView.builder(
          controller: scroll,
          itemExtent: 50,
          itemCount: 30,
          itemBuilder: (_, index) => Text('item $index'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final refresh = controller.callRefresh();
    await tester.pumpAndSettle();
    await refresh;
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final load = controller.callLoad();
    await tester.pumpAndSettle();
    await load;
    expect(haptics, isEmpty);
  });

  testWidgets('subtree configuration sets haptic and explicit edge wins', (
    tester,
  ) async {
    await _mount(
      tester,
      PullRefreshConfiguration(
        header: _header(haptic: PullRefreshHaptic.mediumImpact),
        footer: _footer(haptic: PullRefreshHaptic.lightImpact),
        child: PullRefresh(
          onRefresh: () => PullRefreshResult.success,
          onLoad: () => PullRefreshResult.success,
          child: const SizedBox.expand(),
        ),
      ),
    );
    final down = await dragUp(tester, 110);
    await down.up();
    await tester.pumpAndSettle();
    final up = await dragUp(tester, -110);
    await up.up();
    await tester.pumpAndSettle();
    expect(haptics.map((call) => call.arguments), [
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.lightImpact',
    ]);
    haptics.clear();
    await _mount(
      tester,
      PullRefreshConfiguration(
        header: _header(haptic: PullRefreshHaptic.mediumImpact),
        child: PullRefresh(
          header: _header(haptic: PullRefreshHaptic.heavyImpact),
          onRefresh: () => PullRefreshResult.success,
          child: const SizedBox.expand(),
        ),
      ),
    );
    final explicit = await dragUp(tester, 110);
    await explicit.up();
    await tester.pumpAndSettle();
    expect(haptics.map((call) => call.arguments), [
      'HapticFeedbackType.heavyImpact',
    ]);
  });

  testWidgets('built-in styles forward haptic', (tester) async {
    var refreshes = 0;
    await _mount(
      tester,
      PullRefresh(
        header: PullClassicHeader(haptic: PullRefreshHaptic.selectionClick),
        footer: PullClassicFooter(haptic: PullRefreshHaptic.vibrate),
        onRefresh: () {
          refreshes++;
          return PullRefreshResult.success;
        },
        onLoad: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final down = await dragUp(tester, 110);
    await down.up();
    await tester.pumpAndSettle();
    final up = await dragUp(tester, -110);
    await up.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(haptics.map((call) => call.arguments), [
      'HapticFeedbackType.selectionClick',
      null,
    ]);
  });
}
