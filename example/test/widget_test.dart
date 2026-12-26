import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _pull(
  WidgetTester tester,
  double dy, {
  Offset start = const Offset(400, 350),
}) async {
  final gesture = await tester.startGesture(start);
  await gesture.moveBy(Offset(0, dy.sign * 20));
  await tester.pump();
  await gesture.moveBy(Offset(0, dy - dy.sign * 20));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

Future<void> _finishTask(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
}

Future<void> _openExample(WidgetTester tester, String label) async {
  final entry = find.widgetWithText(ListTile, label);
  tester.state<ScrollableState>(find.byType(Scrollable)).position.jumpTo(0);
  await tester.pump();
  await tester.scrollUntilVisible(
    entry,
    100,
    scrollable: find.byType(Scrollable),
  );
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

void _expectIndicatorBelowHeader(WidgetTester tester, String label) {
  final indicator = find.ancestor(
    of: find.text(label),
    matching: find.byType(Card),
  );
  final indicatorRect = tester.getRect(indicator);
  final headerRect = tester.getRect(find.widgetWithText(Tab, '长列表'));
  expect(indicatorRect.top, greaterThanOrEqualTo(headerRect.bottom));
  expect(
    indicatorRect.bottom,
    lessThanOrEqualTo(tester.getRect(find.byType(PullRefresh)).bottom),
  );
}

void main() {
  testWidgets(
    'fixed custom header keeps content in place throughout the task',
    (tester) async {
      await tester.pumpWidget(const MyApp());
      await _openExample(tester, '自定义指示器');
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(Row, 'Header：'),
          matching: find.byType(DropdownButton<PullRefreshStyle>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('fixed').last);
      await tester.pumpAndSettle();
      void expectNoFade() {
        for (final type in [
          AnimatedOpacity,
          FadeTransition,
          Opacity,
          AnimatedSwitcher,
        ]) {
          expect(
            find.descendant(
              of: find.byType(PullRefresh),
              matching: find.byType(type),
            ),
            findsNothing,
          );
        }
      }

      double scale() => tester
          .widget<ScaleTransition>(
            find.ancestor(
              of: find.textContaining('自定义 Header'),
              matching: find.byType(ScaleTransition),
            ),
          )
          .scale
          .value;
      final body = find.textContaining('普通不可滑动组件');
      final originalTop = tester.getTopLeft(body).dy;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PullRefresh)),
      );
      await gesture.moveBy(const Offset(0, 150));
      await tester.pump();
      expect(tester.getTopLeft(body).dy, originalTop);
      expect(find.text('自定义 Header · 松开刷新'), findsOneWidget);
      expectNoFade();
      await gesture.up();
      await tester.pump();
      expect(tester.getTopLeft(body).dy, originalTop);
      expect(find.text('自定义 Header · 准备刷新'), findsOneWidget);
      expect(scale(), .85);
      expectNoFade();
      await tester.pump(const Duration(milliseconds: 90));
      expect(scale(), inExclusiveRange(.85, 1));
      expectNoFade();
      await tester.pump(const Duration(milliseconds: 110));
      await tester.pump();
      expect(find.text('自定义 Header · 正在刷新'), findsOneWidget);
      expect(scale(), 1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(body).dy, originalTop);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(tester.getTopLeft(body).dy, originalTop);
      await tester.pump(const Duration(milliseconds: 410));
      await tester.pump();
      expect(find.text('自定义 Header · 刷新成功'), findsOneWidget);
      expect(scale(), 1);
      await tester.pump(const Duration(milliseconds: 90));
      expect(scale(), inExclusiveRange(.85, 1));
      expectNoFade();
      await tester.pumpAndSettle();
      expect(find.textContaining('自定义 Header'), findsNothing);
      expect(tester.getTopLeft(body).dy, originalTop);
    },
  );

  for (final isHeader in [true, false]) {
    testWidgets(
      'custom indicator cancellation ignores previous end animation: header=$isHeader',
      (tester) async {
        await tester.pumpWidget(const MyApp());
        await _openExample(tester, '自定义指示器');
        final direction = isHeader ? 1.0 : -1.0;
        await _pull(tester, direction * 150);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 410));
        await tester.pumpAndSettle();

        double scale() => tester
            .widget<ScaleTransition>(
              find.ancestor(
                of: find.textContaining(isHeader ? '自定义 Header' : '自定义 Footer'),
                matching: find.byType(ScaleTransition),
              ),
            )
            .scale
            .value;
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(PullRefresh)),
        );
        await gesture.moveBy(Offset(0, direction * 30));
        await tester.pump();
        expect(scale(), 1);
        await gesture.up();
        await tester.pump();
        expect(scale(), 1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(scale(), 1);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'custom page keeps damped motion on release: header=$isHeader',
      (tester) async {
        await tester.pumpWidget(const MyApp());
        await _openExample(tester, '自定义指示器');
        final body = find.textContaining('普通不可滑动组件');
        final originalTop = tester.getTopLeft(body).dy;
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(PullRefresh)),
        );
        final offsets = <double>[];
        for (var i = 0; i < 3; i++) {
          await gesture.moveBy(Offset(0, isHeader ? 50 : -50));
          await tester.pump();
          final offset = (tester.getTopLeft(body).dy - originalTop).abs();
          expect(offset, greaterThan(0));
          expect(offset, lessThan((i + 1) * 50));
          offsets.add(offset);
        }
        expect(offsets[1], greaterThan(offsets[0]));
        expect(offsets[2], greaterThan(offsets[1]));
        expect(offsets[2] - offsets[1], lessThan(offsets[1] - offsets[0]));

        await gesture.up();
        await tester.pump();
        expect(
          (tester.getTopLeft(body).dy - originalTop).abs(),
          closeTo(offsets.last, .001),
        );
        expect(
          find.text(isHeader ? '自定义 Header · 准备刷新' : '自定义 Footer · 准备加载'),
          findsOneWidget,
        );
        await tester.pump(const Duration(milliseconds: 100));
        final settling = (tester.getTopLeft(body).dy - originalTop).abs();
        expect((settling - 56).abs(), lessThan((offsets.last - 56).abs()));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();
        expect(
          find.text(isHeader ? '自定义 Header · 正在刷新' : '自定义 Footer · 正在加载'),
          findsOneWidget,
        );
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 410));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(body).dy, closeTo(originalTop, .001));
      },
    );
  }

  for (final appearance in [
    'Classic',
    'Material',
    'Cupertino',
    'Bezier',
    'BezierCircle',
    'WaterDrop',
    'WaterDropMaterial',
    'Phoenix',
    'Taurus',
    'Delivery',
  ]) {
    testWidgets(
      'custom page selects $appearance independently for both edges',
      (tester) async {
        final showsResultText =
            appearance == 'Classic' || appearance == 'WaterDrop';
        await tester.pumpWidget(const MyApp());
        await _openExample(tester, '自定义指示器');
        Future<void> select(String label, String value) async {
          final picker = find.widgetWithText(Row, '$label：');
          await tester.tap(
            find.descendant(
              of: picker,
              matching: find.byWidgetPredicate(
                (widget) => widget is DropdownButton,
              ),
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

        await select('Header 外观', appearance);
        final headerType = tester
            .widget<PullRefresh>(find.byType(PullRefresh))
            .header
            .runtimeType;
        expect(headerType.toString(), 'Pull${appearance}Header');
        final expectedStyle = switch (appearance) {
          'Classic' ||
          'Cupertino' ||
          'Bezier' ||
          'BezierCircle' ||
          'Phoenix' ||
          'Taurus' ||
          'Delivery' => PullRefreshStyle.follow,
          'Material' || 'WaterDropMaterial' => PullRefreshStyle.fixed,
          'WaterDrop' => PullRefreshStyle.unFollow,
          _ => null,
        };
        if (expectedStyle != null) {
          expect(
            tester.widget<PullRefresh>(find.byType(PullRefresh)).header.style,
            expectedStyle,
          );
        }
        expect(
          tester
              .widget<PullRefresh>(find.byType(PullRefresh))
              .footer
              .runtimeType
              .toString(),
          '_DemoFooter',
        );
        await select('Footer 外观', appearance);
        expect(
          tester
              .widget<PullRefresh>(find.byType(PullRefresh))
              .footer
              .runtimeType
              .toString(),
          'Pull${appearance}Footer',
        );
        if (expectedStyle != null) {
          expect(
            tester.widget<PullRefresh>(find.byType(PullRefresh)).footer.style,
            expectedStyle,
          );
        }
        await _pull(
          tester,
          150,
          start: tester.getCenter(find.byType(PullRefresh)),
        );
        if (appearance == 'WaterDrop') {
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 650));
        await tester.pump();
        expect(
          find.text('刷新成功'),
          showsResultText ? findsOneWidget : findsNothing,
        );
        await tester.pump(
          Duration(milliseconds: appearance == 'WaterDrop' ? 650 : 450),
        );
        await tester.pumpAndSettle();
        await _pull(
          tester,
          -150,
          start: tester.getCenter(find.byType(PullRefresh)),
        );
        if (appearance == 'WaterDrop') {
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 650));
        await tester.pump();
        expect(
          find.text('加载成功'),
          showsResultText ? findsOneWidget : findsNothing,
        );
        await tester.pump(
          Duration(milliseconds: appearance == 'WaterDrop' ? 650 : 450),
        );
        await tester.pumpAndSettle();
        await select('Header 外观', '自定义缩放');
        expect(
          tester
              .widget<PullRefresh>(find.byType(PullRefresh))
              .header
              .runtimeType
              .toString(),
          '_DemoHeader',
        );
        expect(
          tester
              .widget<PullRefresh>(find.byType(PullRefresh))
              .footer
              .runtimeType
              .toString(),
          'Pull${appearance}Footer',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('indicator appearance selectors fit a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await _openExample(tester, '自定义指示器');
    expect(find.text('Header 外观：'), findsOneWidget);
    expect(find.text('Footer 外观：'), findsOneWidget);
    expect(find.text('设置 noMore'), findsOneWidget);
    expect(find.text('重置 noMore'), findsOneWidget);
    expect(tester.getSize(find.byType(PullRefresh)).height, greaterThan(150));
    expect(tester.takeException(), isNull);
  });

  for (final visibility in PullRefreshVisibility.values) {
    testWidgets('custom page sets and resets noMore: $visibility', (
      tester,
    ) async {
      await tester.pumpWidget(const MyApp());
      await _openExample(tester, '自定义指示器');
      await tester.tap(find.byType(DropdownButton<PullRefreshVisibility>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(visibility.name).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('设置 noMore'));
      await tester.pumpAndSettle();
      expect(find.textContaining('加载状态：noMore'), findsOneWidget);
      expect(
        tester.widget<PullRefresh>(find.byType(PullRefresh)).hasMore,
        isFalse,
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(PullRefresh)),
      );
      await gesture.moveBy(const Offset(0, -150));
      await tester.pump();
      expect(
        find.text('自定义 Footer · 没有更多数据'),
        visibility == PullRefreshVisibility.onDrag ||
                visibility == PullRefreshVisibility.always ||
                visibility == PullRefreshVisibility.contentEmpty
            ? findsOneWidget
            : findsNothing,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.textContaining('加载次数：0'), findsOneWidget);
      expect(find.text('自定义 Footer · 准备加载'), findsNothing);
      expect(find.text('自定义 Footer · 正在加载'), findsNothing);
      await tester.tap(find.text('重置 noMore'));
      await tester.pumpAndSettle();
      expect(find.textContaining('加载状态：可加载'), findsOneWidget);
      expect(
        tester.widget<PullRefresh>(find.byType(PullRefresh)).hasMore,
        isTrue,
      );
      await _pull(
        tester,
        -150,
        start: tester.getCenter(find.byType(PullRefresh)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 410));
      await tester.pumpAndSettle();
      expect(find.textContaining('加载次数：1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('custom indicator demo switches styles and shows task results', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await _openExample(tester, '自定义指示器');
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(Row, 'Header 布局：'),
        matching: find.byType(DropdownButton<IndicatorPosition>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('behind').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<PullRefresh>(find.byType(PullRefresh)).header.position,
      IndicatorPosition.behind,
    );

    await tester.tap(find.byType(DropdownButton<PullRefreshVisibility>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('always').last);
    await tester.pumpAndSettle();
    expect(find.text('自定义 Footer · 上拉加载'), findsOneWidget);

    await _pull(tester, 150, start: const Offset(400, 420));
    expect(find.text('自定义 Header · 准备刷新'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('自定义 Header · 正在刷新'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('自定义 Header · 刷新成功'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 410));
    await tester.pumpAndSettle();
    for (var i = 1; i <= 3; i++) {
      await _pull(tester, -150, start: const Offset(400, 420));
      expect(find.text('自定义 Footer · 准备加载'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('自定义 Footer · 正在加载'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(
        find.text(i == 3 ? '自定义 Footer · 没有更多数据' : '自定义 Footer · 加载成功'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 410));
      await tester.pumpAndSettle();
    }
    expect(find.text('自定义 Footer · 没有更多数据'), findsOneWidget);
    await _pull(tester, 150, start: const Offset(400, 420));
    expect(find.text('自定义 Header · 准备刷新'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 410));
    await tester.pumpAndSettle();
    expect(find.text('自定义 Footer · 上拉加载'), findsOneWidget);
  });

  testWidgets(
    'nested body refresh checks the outer header and supports empty content',
    (tester) async {
      await tester.pumpWidget(const MyApp());
      await _openExample(tester, 'Nested 内层刷新');
      expect(
        find.ancestor(
          of: find.byType(PullRefresh),
          matching: find.byType(NestedScrollView),
        ),
        findsOneWidget,
      );
      final state = tester.state<NestedScrollViewState>(
        find.byType(NestedScrollView),
      );
      state.outerController.jumpTo(60);
      await tester.pumpAndSettle();
      await _pull(tester, 120, start: const Offset(400, 420));
      await tester.pumpAndSettle();
      expect(find.text('刷新 0 次 · 加载 0 次'), findsOneWidget);
      expect(state.outerController.offset, 0);

      await _pull(tester, 150, start: const Offset(400, 420));
      expect(find.text('正在刷新'), findsOneWidget);
      _expectIndicatorBelowHeader(tester, '正在刷新');
      await _finishTask(tester);
      expect(find.text('刷新 1 次 · 加载 0 次'), findsOneWidget);
      state.innerController.jumpTo(
        state.innerController.position.maxScrollExtent,
      );
      await tester.pumpAndSettle();
      await _pull(tester, -150, start: const Offset(400, 420));
      expect(find.text('正在加载'), findsOneWidget);
      await _finishTask(tester);
      expect(find.text('刷新 1 次 · 加载 1 次'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, '空内容'));
      await tester.pumpAndSettle();
      state.outerController.jumpTo(0);
      await tester.pumpAndSettle();
      await _pull(tester, 150, start: const Offset(400, 420));
      expect(find.text('正在刷新'), findsOneWidget);
      _expectIndicatorBelowHeader(tester, '正在刷新');
      await _finishTask(tester);
      expect(find.text('刷新 2 次 · 加载 0 次'), findsOneWidget);
      state.outerController.jumpTo(
        state.outerController.position.maxScrollExtent,
      );
      await tester.pumpAndSettle();
      await _pull(tester, -150, start: const Offset(400, 420));
      expect(find.text('正在加载'), findsOneWidget);
      await _finishTask(tester);
      expect(find.text('刷新 2 次 · 加载 1 次'), findsOneWidget);
    },
  );

  for (final example in [
    (label: 'ListView', type: ListView),
    (label: 'GridView', type: GridView),
    (label: 'SingleChildScrollView', type: SingleChildScrollView),
  ]) {
    testWidgets(
      '${example.label} scrolls, refreshes and loads at its boundaries',
      (tester) async {
        await tester.pumpWidget(const MyApp());
        await _openExample(tester, example.label);
        final content = find.descendant(
          of: find.byType(PullRefresh),
          matching: find.byType(example.type),
        );
        expect(content, findsOneWidget);
        expect(find.text('数据条数：20'), findsOneWidget);
        final state = tester.state<ScrollableState>(
          find.descendant(of: content, matching: find.byType(Scrollable)),
        );

        state.position.jumpTo(state.position.maxScrollExtent / 2);
        await tester.pumpAndSettle();
        final before = state.position.pixels;
        await _pull(tester, 150);
        await tester.pumpAndSettle();
        expect(state.position.pixels, lessThan(before));
        expect(find.text('刷新次数：0'), findsOneWidget);
        expect(find.text('加载次数：0'), findsOneWidget);

        state.position.jumpTo(state.position.maxScrollExtent / 2);
        await tester.pumpAndSettle();
        final beforeUp = state.position.pixels;
        await _pull(tester, -150);
        await tester.pumpAndSettle();
        expect(state.position.pixels, greaterThan(beforeUp));
        expect(find.text('刷新次数：0'), findsOneWidget);
        expect(find.text('加载次数：0'), findsOneWidget);

        state.position.jumpTo(state.position.minScrollExtent);
        await tester.pumpAndSettle();
        await _pull(tester, 150);
        expect(find.text('正在刷新'), findsOneWidget);
        await _finishTask(tester);
        expect(find.text('刷新次数：1'), findsOneWidget);

        for (var i = 1; i <= 2; i++) {
          state.position.jumpTo(state.position.maxScrollExtent);
          await tester.pumpAndSettle();
          await _pull(tester, -150);
          expect(find.text('正在加载'), findsOneWidget);
          await _finishTask(tester);
          expect(find.text('加载次数：$i'), findsOneWidget);
          expect(find.text('数据条数：${20 + i * 10}'), findsOneWidget);
        }
        state.position.jumpTo(state.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(find.text('共 40 条，没有更多数据'), findsOneWidget);
        await _pull(tester, -150);
        expect(find.text('正在加载'), findsNothing);
        expect(find.text('加载次数：2'), findsOneWidget);

        state.position.jumpTo(state.position.minScrollExtent);
        await tester.pumpAndSettle();
        await _pull(tester, 150);
        await _finishTask(tester);
        expect(find.text('刷新次数：2'), findsOneWidget);
        expect(find.text('加载次数：0'), findsOneWidget);
        expect(find.text('数据条数：20'), findsOneWidget);
      },
    );
  }

  testWidgets('independent pages return to menu and start with fresh data', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await _openExample(tester, 'ListView');
    await _pull(tester, 150);
    await _finishTask(tester);
    expect(find.text('刷新次数：1'), findsOneWidget);
    final list = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    list.position.jumpTo(200);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('刷新加载示例'), findsOneWidget);
    expect(find.byType(PullRefresh), findsNothing);

    await _openExample(tester, 'GridView');
    expect(find.text('刷新次数：0'), findsOneWidget);
    expect(find.text('加载次数：0'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openExample(tester, 'ListView');
    expect(find.text('刷新次数：0'), findsOneWidget);
    final reopened = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(reopened.position.pixels, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openExample(tester, '普通组件');
    expect(find.text('刷新次数：0'), findsOneWidget);
    expect(find.text('数据条数：0'), findsOneWidget);
  });

  testWidgets('app starts with fourteen independent example entries', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('刷新加载示例'), findsOneWidget);
    expect(
      tester
          .widget<ListView>(find.byType(ListView))
          .childrenDelegate
          .estimatedChildCount,
      14,
    );
    expect(find.byType(TabBarView), findsNothing);
    expect(find.byType(PullRefresh), findsNothing);
    for (final title in [
      '普通组件',
      'NestedScrollView',
      'ListView',
      'GridView',
      'SingleChildScrollView',
      'Nested 内层刷新',
      '自定义指示器',
      '横向刷新加载',
      'Controller 控制',
      '独立触发配置',
      '自动加载',
      '震动反馈',
      '二楼',
      '参数测试',
    ]) {
      final entry = find.widgetWithText(ListTile, title);
      await tester.scrollUntilVisible(
        entry,
        100,
        scrollable: find.byType(Scrollable),
      );
      expect(entry, findsOneWidget);
    }
  });

  testWidgets('static example refreshes, loads and resets no-more state', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await _openExample(tester, '普通组件');
    await _pull(tester, 150);
    expect(find.text('正在刷新'), findsOneWidget);
    await _finishTask(tester);
    expect(find.text('刷新次数：1'), findsOneWidget);

    for (var i = 1; i <= 3; i++) {
      await _pull(tester, -150);
      expect(find.text('正在加载'), findsOneWidget);
      await _finishTask(tester);
      expect(find.text('加载次数：$i'), findsOneWidget);
    }
    expect(find.text('数据条数：15'), findsOneWidget);
    expect(find.text('没有更多数据，下拉刷新可重置'), findsOneWidget);
    await _pull(tester, -150);
    expect(find.text('正在加载'), findsNothing);
    expect(find.text('加载次数：3'), findsOneWidget);

    await _pull(tester, 150);
    await _finishTask(tester);
    expect(find.text('刷新次数：2'), findsOneWidget);
    expect(find.text('加载次数：0'), findsOneWidget);
    expect(find.text('数据条数：0'), findsOneWidget);
  });

  testWidgets('nested list refreshes and appends pages at the bottom', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await _openExample(tester, 'NestedScrollView');
    expect(find.text('第 1 条数据'), findsOneWidget);
    await _pull(tester, 150);
    expect(find.text('正在刷新'), findsOneWidget);
    await _finishTask(tester);
    expect(find.text('刷新 1 次 · 加载 0 次'), findsOneWidget);

    final state = tester.state<NestedScrollViewState>(
      find.byType(NestedScrollView),
    );
    for (var i = 1; i <= 2; i++) {
      state.innerController.jumpTo(
        state.innerController.position.maxScrollExtent,
      );
      await tester.pumpAndSettle();
      await _pull(tester, -150);
      expect(find.text('正在加载'), findsOneWidget);
      await _finishTask(tester);
      expect(find.text('刷新 1 次 · 加载 $i 次'), findsOneWidget);
    }
    state.innerController.jumpTo(
      state.innerController.position.maxScrollExtent,
    );
    await tester.pumpAndSettle();
    expect(find.text('第 40 条数据'), findsOneWidget);
    expect(find.text('共 40 条，没有更多数据'), findsOneWidget);
    await _pull(tester, -150);
    expect(find.text('正在加载'), findsNothing);
  });

  testWidgets('nested empty tab also refreshes and loads at outer boundaries', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await _openExample(tester, 'NestedScrollView');
    await tester.tap(find.widgetWithText(Tab, '空内容'));
    await tester.pumpAndSettle();
    expect(find.textContaining('NestedScrollView 中的普通组件'), findsOneWidget);

    await _pull(tester, 150);
    expect(find.text('正在刷新'), findsOneWidget);
    await _finishTask(tester);
    expect(find.text('刷新 1 次 · 加载 0 次'), findsOneWidget);

    final state = tester.state<NestedScrollViewState>(
      find.byType(NestedScrollView),
    );
    state.outerController.jumpTo(
      state.outerController.position.maxScrollExtent,
    );
    await tester.pumpAndSettle();
    await _pull(tester, -150);
    expect(find.text('正在加载'), findsOneWidget);
    await _finishTask(tester);
    expect(find.text('刷新 1 次 · 加载 1 次'), findsOneWidget);
  });
}
