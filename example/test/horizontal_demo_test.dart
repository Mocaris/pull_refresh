import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp());
  final entry = find.widgetWithText(ListTile, '横向刷新加载');
  await tester.ensureVisible(entry);
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, String label, String value) async {
  final picker = find.widgetWithText(Row, '$label：');
  await tester.tap(
    find.descendant(
      of: picker,
      matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
    ),
  );
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(
    tester.element(find.text(value).last),
    alignment: .5,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
}

Future<void> _pull(WidgetTester tester, double dx) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(PullRefresh)),
  );
  await gesture.moveBy(Offset(dx.sign * 20, 0));
  await tester.pump();
  await gesture.moveBy(Offset(dx - dx.sign * 20, 0));
  await tester.pump();
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 1200));
  await tester.pumpAndSettle();
}

void _end(WidgetTester tester) {
  final positions = tester.stateList<ScrollableState>(
    find.descendant(
      of: find.byType(PullRefresh),
      matching: find.byType(Scrollable),
    ),
  );
  for (final state in positions) {
    state.position.jumpTo(state.position.maxScrollExtent);
  }
}

void main() {
  testWidgets('horizontal appearance selection restores its default motion', (
    tester,
  ) async {
    await _open(tester);
    for (final (name, style) in [
      ('Material', PullRefreshStyle.fixed),
      ('Cupertino', PullRefreshStyle.follow),
      ('Bezier', PullRefreshStyle.follow),
      ('Classic', PullRefreshStyle.follow),
    ]) {
      await _select(tester, '布局', 'unFollow');
      await _select(tester, '外观', name);
      final refresh = tester.widget<PullRefresh>(find.byType(PullRefresh));
      expect(refresh.header!.style, style);
      expect(refresh.footer!.style, style);
    }
  });

  for (final kind in [
    '普通组件',
    'ListView',
    'GridView',
    'SingleChildScrollView',
    'NestedScrollView',
  ]) {
    testWidgets('horizontal page refreshes, loads and resets no-more: $kind', (
      tester,
    ) async {
      await _open(tester);
      await _select(tester, '组件', kind);
      expect(
        tester.widget<PullRefresh>(find.byType(PullRefresh)).scrollDirection,
        Axis.horizontal,
      );
      await _pull(tester, 140);
      expect(find.text('刷新次数：1 · 加载次数：0 · 数据条数：12'), findsOneWidget);
      for (var loads = 1; loads <= 3; loads++) {
        _end(tester);
        await tester.pump();
        await _pull(tester, -140);
        expect(
          find.text('刷新次数：1 · 加载次数：$loads · 数据条数：${12 + loads * 8}'),
          findsOneWidget,
        );
      }
      expect(
        tester.widget<PullRefresh>(find.byType(PullRefresh)).hasMore,
        isFalse,
      );
      _end(tester);
      await tester.pump();
      await _pull(tester, -140);
      expect(find.text('刷新次数：1 · 加载次数：3 · 数据条数：36'), findsOneWidget);
      final positions = tester.stateList<ScrollableState>(
        find.descendant(
          of: find.byType(PullRefresh),
          matching: find.byType(Scrollable),
        ),
      );
      for (final state in positions.toList().reversed) {
        state.position.jumpTo(state.position.minScrollExtent);
      }
      await tester.pump();
      await _pull(tester, 140);
      expect(find.text('刷新次数：2 · 加载次数：0 · 数据条数：12'), findsOneWidget);
      expect(
        tester.widget<PullRefresh>(find.byType(PullRefresh)).hasMore,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('horizontal page selects all layouts and appearances', (
    tester,
  ) async {
    await _open(tester);
    await _select(tester, '组件', '普通组件');
    final appearances = ['Classic', 'Material', 'Cupertino', 'Bezier'];
    for (var i = 0; i < appearances.length; i++) {
      final style = PullRefreshStyle.values[i % PullRefreshStyle.values.length];
      await _select(tester, '外观', appearances[i]);
      await _select(tester, '布局', style.name);
      final position = i.isEven
          ? IndicatorPosition.above
          : IndicatorPosition.behind;
      await _select(tester, '指示器层级', position.name);
      final refresh = tester.widget<PullRefresh>(find.byType(PullRefresh));
      expect(refresh.header!.position, position);
      expect(refresh.footer!.position, position);
      expect(refresh.header!.style, style);
      expect(refresh.footer!.style, style);
      expect(
        refresh.header!.runtimeType.toString(),
        'Pull${appearances[i]}Header',
      );
      expect(
        refresh.footer!.runtimeType.toString(),
        'Pull${appearances[i]}Footer',
      );
      await _pull(tester, 140);
      expect(find.text('刷新次数：${i + 1} · 加载次数：0 · 数据条数：12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  for (final reverse in [false, true]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'horizontal page applies direction controls: reverse=$reverse rtl=$rtl',
        (tester) async {
          await _open(tester);
          if (reverse) {
            await tester.tap(
              find.descendant(
                of: find.widgetWithText(Row, 'reverse'),
                matching: find.byType(Switch),
              ),
            );
            await tester.pumpAndSettle();
          }
          if (rtl) {
            await tester.tap(
              find.descendant(
                of: find.widgetWithText(Row, 'RTL'),
                matching: find.byType(Switch),
              ),
            );
            await tester.pumpAndSettle();
          }
          final sign = reverse == rtl ? 1.0 : -1.0;
          await _pull(tester, sign * 140);
          expect(find.text('刷新次数：1 · 加载次数：0 · 数据条数：12'), findsOneWidget);
          _end(tester);
          await tester.pump();
          await _pull(tester, -sign * 140);
          expect(find.text('刷新次数：1 · 加载次数：1 · 数据条数：20'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'horizontal page fits narrow screens and its default indicator fits the edge',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _open(tester);
      await _select(tester, '组件', '普通组件');
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PullRefresh)),
      );
      await gesture.moveBy(const Offset(140, 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
      expect(find.text('刷新次数：1 · 加载次数：0 · 数据条数：12'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
