import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp());
  final entry = find.widgetWithText(ListTile, '震动反馈');
  await tester.scrollUntilVisible(
    entry,
    100,
    scrollable: find.byType(Scrollable),
  );
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1200));
  await tester.pumpAndSettle();
}

Future<TestGesture> _drag(WidgetTester tester, double dy) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(PullRefresh)),
  );
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  return gesture;
}

Future<void> _pull(WidgetTester tester, double dy) async {
  final gesture = await _drag(tester, dy);
  await gesture.up();
  await _finish(tester);
}

Future<void> _select(WidgetTester tester, String label, String value) async {
  await tester.tap(
    find.descendant(
      of: find.widgetWithText(Row, label),
      matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
    ),
  );
  await tester.pumpAndSettle();
  final option = find.text(value).last;
  await tester.ensureVisible(option);
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pumpAndSettle();
}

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

  testWidgets('haptic page defaults and triggers refresh/load feedback', (
    tester,
  ) async {
    await _open(tester);
    final refresh = tester.widget<PullRefresh>(find.byType(PullRefresh));
    expect(refresh.header!.haptic, PullRefreshHaptic.mediumImpact);
    expect(refresh.footer!.haptic, PullRefreshHaptic.lightImpact);
    expect(find.textContaining('Header 震动：mediumImpact'), findsOneWidget);
    expect(find.textContaining('Footer 震动：lightImpact'), findsOneWidget);

    final down = await _drag(tester, 150);
    expect(haptics, hasLength(1));
    expect(haptics.single.arguments, 'HapticFeedbackType.mediumImpact');
    await down.up();
    await _finish(tester);
    expect(find.text('刷新次数：1 · 加载次数：0'), findsOneWidget);

    final up = await _drag(tester, -150);
    expect(haptics, hasLength(2));
    expect(haptics.last.arguments, 'HapticFeedbackType.lightImpact');
    await up.up();
    await _finish(tester);
    expect(find.text('刷新次数：1 · 加载次数：1'), findsOneWidget);
  });

  testWidgets('haptic page pickers update both edges', (tester) async {
    await _open(tester);
    await _select(tester, 'Header 震动：', 'heavyImpact');
    await _select(tester, 'Footer 震动：', 'none');
    var refresh = tester.widget<PullRefresh>(find.byType(PullRefresh));
    expect(refresh.header!.haptic, PullRefreshHaptic.heavyImpact);
    expect(refresh.footer!.haptic, PullRefreshHaptic.none);

    final down = await _drag(tester, 150);
    expect(haptics.map((call) => call.arguments), [
      'HapticFeedbackType.heavyImpact',
    ]);
    await down.up();
    await _finish(tester);

    await _pull(tester, -150);
    expect(haptics, hasLength(1));
    expect(find.text('刷新次数：1 · 加载次数：1'), findsOneWidget);

    await _select(tester, 'Footer 震动：', 'vibrate');
    refresh = tester.widget<PullRefresh>(find.byType(PullRefresh));
    expect(refresh.footer!.haptic, PullRefreshHaptic.vibrate);
    await _pull(tester, -150);
    expect(haptics, hasLength(2));
    expect(haptics.last.method, 'HapticFeedback.vibrate');
    expect(haptics.last.arguments, isNull);
    expect(find.text('刷新次数：1 · 加载次数：2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('haptic page fits a narrow screen and returns to menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _open(tester);
    expect(tester.getSize(find.byType(PullRefresh)).height, greaterThan(100));
    expect(find.text('Header 震动：'), findsOneWidget);
    expect(find.text('Footer 震动：'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('刷新加载示例'), findsOneWidget);
  });
}
