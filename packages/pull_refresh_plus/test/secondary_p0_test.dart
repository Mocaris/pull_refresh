import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Widget _phasePanel(
  PullRefreshSecondaryState state,
  void Function(PullRefreshSecondaryState) capture,
) {
  capture(state);
  return ColoredBox(
    color: const Color(0xff224466),
    child: Center(child: Text('panel:${state.phase.name}')),
  );
}

Future<TestGesture> _drag(WidgetTester tester, Offset start, double dy) async {
  final gesture = await tester.startGesture(start);
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  return gesture;
}

void main() {
  testWidgets('retracting during drag reports closing and reopens below it', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    PullRefreshSecondaryState? latest;
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: (_, state) => Text(state.label),
        ),
        secondaryHeader: PullRefreshSecondary(
          extent: 300,
          builder: (_, state) => _phasePanel(state, (value) => latest = value),
        ),
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final open = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await open;
    expect(latest!.phase, PullRefreshSecondaryPhase.open);
    expect(latest!.willClose, isFalse);

    final gesture = await tester.startGesture(const Offset(400, 150));
    await gesture.moveBy(const Offset(0, -130));
    await tester.pump();
    expect(latest!.phase, PullRefreshSecondaryPhase.closing);
    expect(latest!.willClose, isTrue);
    expect(find.text('panel:closing'), findsOneWidget);

    await gesture.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(latest!.phase, PullRefreshSecondaryPhase.open);
    expect(latest!.willClose, isFalse);
    expect(find.text('panel:open'), findsOneWidget);

    await gesture.moveBy(const Offset(0, -90));
    await tester.pump();
    expect(latest!.phase, PullRefreshSecondaryPhase.closing);
    expect(latest!.willClose, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('panel:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('panel scrollable and PullRefreshIgnore do not close the panel', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    PullRefreshSecondaryState? latest;
    const handleKey = ValueKey('panel handle');
    const listKey = ValueKey('panel list');
    const ignoredKey = ValueKey('panel ignored');
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: (_, state) => Text(state.label),
        ),
        secondaryHeader: PullRefreshSecondary(
          extent: 300,
          builder: (_, state) => _panelBody(
            state,
            (value) => latest = value,
            scroll,
            handleKey,
            listKey,
            ignoredKey,
          ),
        ),
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final open = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await open;
    expect(find.text('panel:open'), findsOneWidget);

    final listDrag = await tester.startGesture(
      tester.getCenter(find.byKey(listKey)),
    );
    await listDrag.moveBy(const Offset(0, -120));
    await tester.pump();
    await listDrag.up();
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(latest!.phase, PullRefreshSecondaryPhase.open);
    expect(find.text('panel:open'), findsOneWidget);

    final ignoredBefore = latest!.offset;
    final ignoredDrag = await _drag(
      tester,
      tester.getCenter(find.byKey(ignoredKey)),
      -120,
    );
    expect(latest!.phase, PullRefreshSecondaryPhase.open);
    expect(latest!.offset, ignoredBefore);
    await ignoredDrag.up();
    await tester.pumpAndSettle();
    expect(find.text('panel:open'), findsOneWidget);

    final handleDrag = await _drag(
      tester,
      tester.getCenter(find.byKey(handleKey)),
      -110,
    );
    expect(latest!.phase, PullRefreshSecondaryPhase.closing);
    await handleDrag.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('panel:'), findsNothing);

    final reopen = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await reopen;
    expect(find.text('panel:open'), findsOneWidget);
    final close = controller.closeHeaderSecondary();
    await tester.pumpAndSettle();
    await close;
    expect(find.textContaining('panel:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('secondary gesture works without an onRefresh callback', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    PullRefreshSecondaryState? latest;
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: (_, state) => Text(state.label),
        ),
        secondaryHeader: PullRefreshSecondary(
          extent: 300,
          builder: (_, state) => _phasePanel(state, (value) => latest = value),
        ),
        child: const SizedBox.expand(),
      ),
    );
    final gesture = await _drag(tester, const Offset(400, 300), 220);
    expect(latest!.phase, PullRefreshSecondaryPhase.armed);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(latest!.phase, PullRefreshSecondaryPhase.open);

    final close = controller.closeHeaderSecondary();
    await tester.pumpAndSettle();
    await close;
    expect(find.textContaining('panel:'), findsNothing);

    final short = await _drag(tester, const Offset(400, 300), 130);
    await short.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('panel:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('open panel excludes underlying semantics and focus', (
    tester,
  ) async {
    final controller = PullRefreshController();
    final semantics = tester.ensureSemantics();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: (_, state) => Text(state.label),
        ),
        secondaryHeader: PullRefreshSecondary(
          extent: 300,
          builder: (_, state) => ColoredBox(
            color: const Color(0xff224466),
            child: Center(child: Text('二楼内容 · ${state.phase.name}')),
          ),
        ),
        onRefresh: () => PullRefreshResult.success,
        child: const Center(child: Text('底层入口')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('底层入口'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PullRefresh),
        matching: find.byType(ExcludeFocus),
      ),
      findsNothing,
    );

    final open = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await open;
    expect(find.bySemanticsLabel('底层入口'), findsNothing);
    expect(find.bySemanticsLabel('二楼内容 · open'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PullRefresh),
        matching: find.byType(ExcludeFocus),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(PullRefresh),
        matching: find.byType(ExcludeSemantics),
      ),
      findsWidgets,
    );

    final close = controller.closeHeaderSecondary();
    await tester.pumpAndSettle();
    await close;
    expect(find.bySemanticsLabel('底层入口'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PullRefresh),
        matching: find.byType(ExcludeFocus),
      ),
      findsNothing,
    );
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('system back closes secondary before popping the route', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('首页')),
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('二楼测试路由')),
                      body: PullRefresh(
                        controller: controller,
                        header: PullRefreshHeader(
                          style: PullRefreshStyle.follow,
                          builder: (_, state) => Text(state.label),
                        ),
                        secondaryHeader: PullRefreshSecondary(
                          extent: 300,
                          builder: (_, state) => ColoredBox(
                            color: const Color(0xff224466),
                            child: Center(
                              child: Text('panel:${state.phase.name}'),
                            ),
                          ),
                        ),
                        onRefresh: () => PullRefreshResult.success,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                child: const Text('进入页面'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('进入页面'));
    await tester.pumpAndSettle();
    expect(find.text('二楼测试路由'), findsOneWidget);
    final open = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await open;
    expect(find.text('panel:open'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('二楼测试路由'), findsOneWidget);
    expect(find.textContaining('panel:'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('二楼测试路由'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('controller can reopen while secondary is closing', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: (_, state) => Text(state.label),
        ),
        secondaryHeader: PullRefreshSecondary(
          extent: 300,
          builder: (_, state) => _phasePanel(state, (_) {}),
        ),
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final open = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await open;
    final close = controller.closeHeaderSecondary();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final reopen = controller.openHeaderSecondary();
    await tester.pumpAndSettle();
    await reopen;
    await close;
    expect(find.text('panel:open'), findsOneWidget);
    final finalClose = controller.closeHeaderSecondary();
    await tester.pumpAndSettle();
    await finalClose;
    expect(find.textContaining('panel:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('controller can close secondary while it is opening', (
    tester,
  ) async {
    final controller = PullRefreshController();
    addTearDown(controller.dispose);
    await _mount(
      tester,
      PullRefresh(
        controller: controller,
        header: PullRefreshHeader(
          style: PullRefreshStyle.follow,
          builder: (_, state) => Text(state.label),
        ),
        secondaryHeader: PullRefreshSecondary(
          extent: 300,
          builder: (_, state) => _phasePanel(state, (_) {}),
        ),
        onRefresh: () => PullRefreshResult.success,
        child: const SizedBox.expand(),
      ),
    );
    final open = controller.openHeaderSecondary();
    await tester.pump();
    final close = controller.closeHeaderSecondary();
    await tester.pumpAndSettle();
    await close;
    await open;
    expect(find.textContaining('panel:'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Widget _panelBody(
  PullRefreshSecondaryState state,
  void Function(PullRefreshSecondaryState) capture,
  ScrollController scroll,
  Key handleKey,
  Key listKey,
  Key ignoredKey,
) {
  return LayoutBuilder(
    builder: (context, constraints) {
      capture(state);
      if (constraints.maxHeight < 140) {
        return ColoredBox(
          color: const Color(0xff224466),
          child: Center(child: Text('panel:${state.phase.name}')),
        );
      }
      return Column(
        children: [
          SizedBox(
            key: handleKey,
            height: 50,
            child: ColoredBox(
              color: const Color(0xff335577),
              child: Center(child: Text('panel:${state.phase.name}')),
            ),
          ),
          Expanded(
            child: ListView.builder(
              key: listKey,
              controller: scroll,
              itemExtent: 40,
              itemCount: 30,
              itemBuilder: (_, index) => Text('二楼列表项 ${index + 1}'),
            ),
          ),
          PullRefreshIgnore(
            child: SizedBox(
              key: ignoredKey,
              height: 50,
              child: const ColoredBox(
                color: Color(0xff446688),
                child: Center(child: Text('忽略关闭拖动')),
              ),
            ),
          ),
        ],
      );
    },
  );
}
