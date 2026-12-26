import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart'
    show
        Card,
        DefaultTabController,
        MaterialApp,
        Scaffold,
        SliverAppBar,
        TabBarView,
        TabController,
        TextButton;
import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

const _start = Offset(400, 300);

Future<void> _mount(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

Future<TestGesture> _drag(
  WidgetTester tester,
  Offset delta, {
  Offset start = _start,
}) async {
  final gesture = await tester.startGesture(start);
  await gesture.moveBy(delta * 0.1);
  await tester.pump();
  await gesture.moveBy(delta * 0.9);
  await tester.pump();
  return gesture;
}

Widget _list({
  ScrollController? controller,
  ScrollPhysics? physics,
  bool reverse = false,
}) => ListView.builder(
  controller: controller,
  physics: physics,
  reverse: reverse,
  itemExtent: 50,
  itemCount: 80,
  itemBuilder: (_, index) => Text('item $index'),
);

Widget _nested({
  required GlobalKey<NestedScrollViewState> nestedKey,
  required Widget body,
  bool floating = false,
}) => NestedScrollView(
  key: nestedKey,
  floatHeaderSlivers: floating,
  headerSliverBuilder: (_, _) => [
    SliverAppBar(
      title: const Text('Header'),
      expandedHeight: 180,
      pinned: true,
      floating: floating,
    ),
  ],
  body: body,
);

class _KeepAliveList extends StatefulWidget {
  const _KeepAliveList({super.key});

  @override
  State<_KeepAliveList> createState() => _KeepAliveListState();
}

class _KeepAliveListState extends State<_KeepAliveList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _list();
  }
}

void main() {
  for (final toolbarHeight in [56.0, 96.0]) {
    testWidgets(
      'body indicator clears the pinned header, toolbarHeight=$toolbarHeight',
      (tester) async {
        final task = Completer<void>();
        const headerBottomKey = ValueKey('header bottom');
        await _mount(
          tester,
          NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverOverlapAbsorber(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                  context,
                ),
                sliver: SliverAppBar(
                  pinned: true,
                  expandedHeight: 200,
                  toolbarHeight: toolbarHeight,
                  bottom: const PreferredSize(
                    preferredSize: Size.fromHeight(40),
                    child: SizedBox(height: 40, key: headerBottomKey),
                  ),
                ),
              ),
            ],
            body: Builder(
              builder: (context) => PullRefresh(
                onRefresh: () => task.future,
                child: CustomScrollView(
                  slivers: [
                    SliverOverlapInjector(
                      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                        context,
                      ),
                    ),
                    SliverFixedExtentList(
                      itemExtent: 50,
                      delegate: SliverChildBuilderDelegate(
                        (_, index) => Text('item $index'),
                        childCount: 80,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        void expectVisible(String label) {
          final indicator = tester.getRect(
            find.ancestor(of: find.text(label), matching: find.byType(Card)),
          );
          expect(
            indicator.top,
            greaterThanOrEqualTo(
              tester.getRect(find.byKey(headerBottomKey)).bottom,
            ),
          );
          expect(
            indicator.bottom,
            lessThanOrEqualTo(tester.getRect(find.byType(PullRefresh)).bottom),
          );
        }

        final gesture = await _drag(tester, const Offset(0, 150));
        expect(find.text('松开刷新'), findsOneWidget);
        await gesture.up();
        await tester.pump();
        expectVisible('正在刷新');
        task.complete();
        await tester.pumpAndSettle();
      },
    );
  }

  for (final floating in [false, true]) {
    for (final staticBody in [false, true]) {
      testWidgets(
        'body refresh waits for its ancestor, floating=$floating static=$staticBody',
        (tester) async {
          final key = GlobalKey<NestedScrollViewState>();
          var calls = 0;
          await _mount(
            tester,
            _nested(
              nestedKey: key,
              floating: floating,
              body: PullRefresh(
                onRefresh: () async {
                  calls++;
                },
                child: staticBody
                    ? const Center(child: Text('Static body'))
                    : _list(),
              ),
            ),
          );
          final outer = key.currentState!.outerController;
          outer.jumpTo(60);
          await tester.pump();
          final first = await _drag(tester, const Offset(0, 120));
          await first.up();
          await tester.pumpAndSettle();
          expect(calls, 0);
          expect(outer.offset, 0);
          final second = await _drag(tester, const Offset(0, 150));
          await second.up();
          await tester.pumpAndSettle();
          expect(calls, 1);
        },
      );
    }
  }

  testWidgets(
    'body refresh ignores header drags and loads at the inner bottom',
    (tester) async {
      final key = GlobalKey<NestedScrollViewState>();
      var refreshes = 0;
      var loads = 0;
      await _mount(
        tester,
        _nested(
          nestedKey: key,
          body: PullRefresh(
            onRefresh: () async {
              refreshes++;
            },
            onLoad: () async {
              loads++;
            },
            child: _list(),
          ),
        ),
      );
      final header = await _drag(
        tester,
        const Offset(0, 150),
        start: const Offset(400, 80),
      );
      await header.up();
      await tester.pumpAndSettle();
      expect(refreshes, 0);
      final state = key.currentState!;
      state.outerController.jumpTo(
        state.outerController.position.maxScrollExtent,
      );
      await tester.pump();
      final inside = await _drag(tester, const Offset(0, -150));
      await inside.up();
      await tester.pumpAndSettle();
      expect(loads, 0);
      state.innerController.jumpTo(
        state.innerController.position.maxScrollExtent,
      );
      await tester.pump();
      final bottom = await _drag(tester, const Offset(0, -150));
      await bottom.up();
      await tester.pumpAndSettle();
      expect(loads, 1);
    },
  );

  testWidgets(
    'static content refreshes only on release and waits for the task',
    (tester) async {
      final task = Completer<void>();
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () {
            calls++;
            return task.future;
          },
          child: const Center(child: Text('Static content')),
        ),
      );
      final gesture = await _drag(tester, const Offset(0, 150));
      expect(calls, 0);
      expect(find.text('松开刷新'), findsOneWidget);
      await gesture.up();
      await tester.pump();
      expect(calls, 1);
      expect(find.text('正在刷新'), findsOneWidget);
      final again = await _drag(tester, const Offset(0, 150));
      await again.up();
      expect(calls, 1);
      task.complete();
      await tester.pumpAndSettle();
      expect(find.text('正在刷新'), findsNothing);
    },
  );

  testWidgets('static content can load upwards', (tester) async {
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        onLoad: () async {
          loads++;
        },
        child: const Center(child: Text('Static content')),
      ),
    );
    final gesture = await _drag(tester, const Offset(0, -150));
    expect(find.text('松开加载'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(loads, 1);
  });

  testWidgets('short non-scrollable list supports both directions', (
    tester,
  ) async {
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          refreshes++;
        },
        onLoad: () async {
          loads++;
        },
        child: ListView(children: const [Text('short')]),
      ),
    );
    final down = await _drag(tester, const Offset(0, 150));
    await down.up();
    await tester.pumpAndSettle();
    final up = await _drag(tester, const Offset(0, -150));
    await up.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(loads, 1);
  });

  testWidgets('small, reversed and cancelled pulls do not trigger', (
    tester,
  ) async {
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        child: const Center(child: Text('Static content')),
      ),
    );
    final small = await _drag(tester, const Offset(0, 50));
    await small.up();
    final reversed = await _drag(tester, const Offset(0, 150));
    await reversed.moveBy(const Offset(0, -100));
    await reversed.up();
    final cancelled = await _drag(tester, const Offset(0, 150));
    await cancelled.cancel();
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('松开刷新'), findsNothing);
  });

  testWidgets(
    'horizontal gesture stays horizontal even if it later moves vertically',
    (tester) async {
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () async {
            calls++;
          },
          child: const Center(child: Text('Static content')),
        ),
      );
      final gesture = await _drag(tester, const Offset(150, 0));
      await gesture.moveBy(const Offset(0, 150));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, 0);
    },
  );

  testWidgets(
    'another pointer cancels the pull until all pointers are lifted',
    (tester) async {
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () async {
            calls++;
          },
          child: const Center(child: Text('Static content')),
        ),
      );
      final first = await _drag(tester, const Offset(0, 150));
      final second = await tester.startGesture(
        const Offset(420, 300),
        pointer: 2,
      );
      await first.up();
      await second.moveBy(const Offset(0, 150));
      await second.up();
      await tester.pumpAndSettle();
      expect(calls, 0);
    },
  );

  testWidgets('hasMore disables load without disabling refresh', (
    tester,
  ) async {
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        hasMore: false,
        onRefresh: () async {
          refreshes++;
        },
        onLoad: () async {
          loads++;
        },
        child: const Center(child: Text('Static content')),
      ),
    );
    final up = await _drag(tester, const Offset(0, -150));
    await up.up();
    final down = await _drag(tester, const Offset(0, 150));
    await down.up();
    await tester.pumpAndSettle();
    expect(loads, 0);
    expect(refreshes, 1);
  });

  testWidgets('refresh and load share a task lock', (tester) async {
    final task = Completer<void>();
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () => task.future,
        onLoad: () async {
          loads++;
        },
        child: const Center(child: Text('Static content')),
      ),
    );
    final down = await _drag(tester, const Offset(0, 150));
    await down.up();
    final up = await _drag(tester, const Offset(0, -150));
    await up.up();
    expect(loads, 0);
    task.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('failed task reports its error and allows retry', (tester) async {
    final error = StateError('network failed');
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          if (++calls == 1) throw error;
        },
        child: const Center(child: Text('Static content')),
      ),
    );
    final first = await _drag(tester, const Offset(0, 150));
    await first.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), same(error));
    final retry = await _drag(tester, const Offset(0, 150));
    await retry.up();
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('task can finish after widget disposal', (tester) async {
    final task = Completer<void>();
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () => task.future,
        child: const Center(child: Text('Static content')),
      ),
    );
    final gesture = await _drag(tester, const Offset(0, 150));
    await gesture.up();
    await tester.pumpWidget(const SizedBox());
    task.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('list scrolling inside its range does not trigger either task', (
    tester,
  ) async {
    final controller = ScrollController(initialScrollOffset: 500);
    addTearDown(controller.dispose);
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        onLoad: () async {
          calls++;
        },
        child: _list(controller: controller),
      ),
    );
    final down = await _drag(tester, const Offset(0, 150));
    await down.up();
    await tester.pumpAndSettle();
    expect(controller.offset, lessThan(500));
    final up = await _drag(tester, const Offset(0, -150));
    await up.up();
    await tester.pumpAndSettle();
    expect(calls, 0);
  });

  testWidgets(
    'same gesture reaches the top and counts only leftover distance',
    (tester) async {
      final controller = ScrollController(initialScrollOffset: 60);
      addTearDown(controller.dispose);
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          header: const PullRefreshIndicator(style: PullRefreshStyle.follow),
          onRefresh: () async {
            calls++;
          },
          child: _list(
            controller: controller,
            physics: const ClampingScrollPhysics(),
          ),
        ),
      );
      final gesture = await tester.startGesture(_start);
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(controller.offset, 0);
      expect(find.text('松开刷新'), findsNothing);
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      expect(find.text('松开刷新'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, 1);
    },
  );

  for (final bouncing in [false, true]) {
    testWidgets('list refresh and load with bouncing=$bouncing', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var refreshes = 0;
      var loads = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () async {
            refreshes++;
          },
          onLoad: () async {
            loads++;
          },
          child: _list(
            controller: controller,
            physics: bouncing
                ? const BouncingScrollPhysics()
                : const ClampingScrollPhysics(),
          ),
        ),
      );
      final down = await _drag(tester, const Offset(0, 150));
      await down.up();
      await tester.pumpAndSettle();
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      final up = await _drag(tester, const Offset(0, -150));
      await up.up();
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      expect(loads, 1);
    });
  }

  testWidgets('reverse list maps finger direction to the visual boundary', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          refreshes++;
        },
        onLoad: () async {
          loads++;
        },
        child: _list(controller: controller, reverse: true),
      ),
    );
    final up = await _drag(tester, const Offset(0, -150));
    await up.up();
    await tester.pumpAndSettle();
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    final down = await _drag(tester, const Offset(0, 150));
    await down.up();
    await tester.pumpAndSettle();
    expect(loads, 1);
    expect(refreshes, 1);
  });

  for (final floating in [false, true]) {
    testWidgets('nested inner and outer must reach top, floating=$floating', (
      tester,
    ) async {
      final key = GlobalKey<NestedScrollViewState>();
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          onRefresh: () async {
            calls++;
          },
          child: _nested(nestedKey: key, body: _list(), floating: floating),
        ),
      );
      final outer = key.currentState!.outerController;
      outer.jumpTo(60);
      await tester.pump();
      expect(outer.offset, 60);
      final first = await _drag(tester, const Offset(0, 120));
      await first.up();
      await tester.pumpAndSettle();
      expect(calls, 0, reason: 'expanding the header consumes the drag');
      expect(outer.offset, 0);
      final second = await _drag(tester, const Offset(0, 150));
      await second.up();
      await tester.pumpAndSettle();
      expect(calls, 1);
    });
  }

  testWidgets('nested inner still scrolls when outer is already at top', (
    tester,
  ) async {
    final key = GlobalKey<NestedScrollViewState>();
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        child: _nested(nestedKey: key, body: _list(), floating: true),
      ),
    );
    final state = key.currentState!;
    final collapse = await _drag(tester, const Offset(0, -700));
    await collapse.up();
    await tester.pumpAndSettle();
    final expand = await _drag(tester, const Offset(0, 220));
    await expand.up();
    await tester.pumpAndSettle();
    expect(state.outerController.offset, 0);
    final before = state.innerController.offset;
    expect(before, greaterThan(150));
    final gesture = await _drag(tester, const Offset(0, 150));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(state.innerController.offset, lessThan(before));
  });

  for (final floating in [false, true]) {
    testWidgets('nested header drag drains inner list before arming refresh: '
        'floating=$floating', (tester) async {
      final controller = PullRefreshController();
      addTearDown(controller.dispose);
      final key = GlobalKey<NestedScrollViewState>();
      var calls = 0;
      await _mount(
        tester,
        PullRefresh(
          controller: controller,
          onRefresh: () async {
            calls++;
          },
          child: _nested(nestedKey: key, body: _list(), floating: floating),
        ),
      );
      final state = key.currentState!;
      state.innerController.position.correctPixels(300);
      await tester.pumpAndSettle();
      expect(state.outerController.offset, 0);
      expect(state.innerController.offset, 300);

      final header = await tester.startGesture(const Offset(400, 80));
      await header.moveBy(const Offset(0, 10));
      await tester.pump();
      await header.moveBy(const Offset(0, 90));
      await tester.pump();
      expect(controller.headerState!.offset, 0);
      expect(state.outerController.offset, 0);
      expect(state.innerController.offset, lessThan(300));
      await header.up();
      await tester.pumpAndSettle();
      expect(calls, 0);

      final pull = await tester.startGesture(const Offset(400, 80));
      await pull.moveBy(const Offset(0, 10));
      await tester.pump();
      await pull.moveBy(const Offset(0, 390));
      await tester.pump();
      expect(controller.headerState!.phase, PullRefreshPhase.armed);
      await pull.up();
      await tester.pumpAndSettle();
      expect(calls, 1);
    });
  }

  testWidgets('nested load waits for the inner bottom', (tester) async {
    final key = GlobalKey<NestedScrollViewState>();
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        onLoad: () async {
          loads++;
        },
        child: _nested(nestedKey: key, body: _list()),
      ),
    );
    final state = key.currentState!;
    state.outerController.jumpTo(
      state.outerController.position.maxScrollExtent,
    );
    await tester.pump();
    final first = await _drag(tester, const Offset(0, -150));
    await first.up();
    await tester.pumpAndSettle();
    expect(loads, 0);
    state.innerController.jumpTo(
      state.innerController.position.maxScrollExtent,
    );
    await tester.pump();
    final second = await _drag(tester, const Offset(0, -150));
    await second.up();
    await tester.pumpAndSettle();
    expect(loads, 1);
  });

  testWidgets('nested static body still respects the collapsible header', (
    tester,
  ) async {
    final key = GlobalKey<NestedScrollViewState>();
    var refreshes = 0;
    var loads = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          refreshes++;
        },
        onLoad: () async {
          loads++;
        },
        child: _nested(
          nestedKey: key,
          body: const Center(child: Text('Empty')),
        ),
      ),
    );
    final down = await _drag(tester, const Offset(0, 150));
    await down.up();
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    final firstUp = await _drag(tester, const Offset(0, -150));
    await firstUp.up();
    await tester.pumpAndSettle();
    expect(loads, 0);
    final secondUp = await _drag(tester, const Offset(0, -150));
    await secondUp.up();
    await tester.pumpAndSettle();
    expect(loads, 1);
  });

  testWidgets('a sibling list outside the hit path cannot block refresh', (
    tester,
  ) async {
    final other = ScrollController(initialScrollOffset: 400);
    addTearDown(other.dispose);
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        child: Row(
          children: [
            Expanded(child: _list()),
            Expanded(child: _list(controller: other)),
          ],
        ),
      ),
    );
    final gesture = await _drag(
      tester,
      const Offset(0, 150),
      start: const Offset(200, 300),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(other.offset, 400);
  });

  testWidgets('programmatic scrolling does not trigger tasks', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        onLoad: () async {
          calls++;
        },
        child: _list(
          controller: controller,
          physics: const BouncingScrollPhysics(),
        ),
      ),
    );
    controller.jumpTo(-150);
    await tester.pumpAndSettle();
    controller.jumpTo(controller.position.maxScrollExtent + 150);
    await tester.pumpAndSettle();
    expect(calls, 0);
  });

  testWidgets('one nested drag crosses both layers before arming', (
    tester,
  ) async {
    final key = GlobalKey<NestedScrollViewState>();
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        header: const PullRefreshIndicator(style: PullRefreshStyle.follow),
        onRefresh: () async {
          calls++;
        },
        child: _nested(nestedKey: key, body: _list()),
      ),
    );
    final scroll = await _drag(tester, const Offset(0, -300));
    await scroll.up();
    await tester.pumpAndSettle();
    final state = key.currentState!;
    expect(state.outerController.offset, greaterThan(0));
    expect(state.innerController.offset, greaterThan(0));
    final gesture = await tester.startGesture(_start);
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    final available =
        state.outerController.offset + state.innerController.offset;
    await gesture.moveBy(Offset(0, available + 40));
    await tester.pump();
    expect(state.outerController.offset, 0);
    expect(state.innerController.offset, 0);
    expect(find.text('松开刷新'), findsNothing);
    await gesture.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(find.text('松开刷新'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('kept-alive tab positions do not block the current tab', (
    tester,
  ) async {
    final key = GlobalKey<NestedScrollViewState>();
    final firstPage = GlobalKey();
    final secondPage = GlobalKey();
    late TabController tabs;
    var calls = 0;
    await _mount(
      tester,
      DefaultTabController(
        length: 2,
        child: Builder(
          builder: (context) {
            tabs = DefaultTabController.of(context);
            return PullRefresh(
              onRefresh: () async {
                calls++;
              },
              child: _nested(
                nestedKey: key,
                body: TabBarView(
                  children: [
                    _KeepAliveList(key: firstPage),
                    _KeepAliveList(key: secondPage),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    tabs.animateTo(1);
    await tester.pumpAndSettle();
    tabs.animateTo(0);
    await tester.pumpAndSettle();
    expect(key.currentState!.innerController.positions.length, 2);
    final inactive = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(secondPage, skipOffstage: false),
        matching: find.byType(Scrollable, skipOffstage: false),
      ),
    );
    // Set a retained offstage offset independently of the shared coordinator.
    inactive.position.correctPixels(500);
    final gesture = await _drag(tester, const Offset(0, 150));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('scroll wheel events never trigger refresh or load', (
    tester,
  ) async {
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        onLoad: () async {
          calls++;
        },
        child: const Center(child: Text('Static content')),
      ),
    );
    await tester.sendEventToBinding(
      const PointerScrollEvent(position: _start, scrollDelta: Offset(0, -200)),
    );
    await tester.pumpAndSettle();
    expect(calls, 0);
  });

  testWidgets('ordinary child taps are preserved', (tester) async {
    var taps = 0;
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        child: Center(
          child: TextButton(
            onPressed: () {
              taps++;
            },
            child: const Text('button'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('button'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(calls, 0);
  });

  testWidgets('semantics can refresh without a drag', (tester) async {
    final handle = tester.ensureSemantics();
    var calls = 0;
    await _mount(
      tester,
      PullRefresh(
        onRefresh: () async {
          calls++;
        },
        child: const Center(child: Text('Static content')),
      ),
    );
    tester.semantics.customAction(
      find.semantics.byAction(SemanticsAction.customAction),
      const CustomSemanticsAction(label: '刷新'),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);
    handle.dispose();
  });
}
