import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

class HorizontalRefreshPage extends StatefulWidget {
  const HorizontalRefreshPage({super.key});

  @override
  State<HorizontalRefreshPage> createState() => _HorizontalRefreshPageState();
}

enum _Content {
  plain('普通组件'),
  list('ListView'),
  grid('GridView'),
  single('SingleChildScrollView'),
  nested('NestedScrollView');

  const _Content(this.label);
  final String label;
}

enum _Appearance {
  classic('Classic'),
  material('Material'),
  cupertino('Cupertino'),
  bezier('Bezier');

  const _Appearance(this.label);
  final String label;
}

class _HorizontalRefreshPageState extends State<HorizontalRefreshPage> {
  _Content _content = _Content.list;
  _Appearance _appearance = _Appearance.classic;
  PullRefreshStyle _style = PullRefreshStyle.follow;
  IndicatorPosition _position = IndicatorPosition.above;
  bool _reverse = false;
  bool _rtl = false;
  int _items = 12;
  int _refreshes = 0;
  int _loads = 0;

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _items = 12;
      _loads = 0;
      _refreshes++;
    });
  }

  Future<void> _load() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _items += 8;
      _loads++;
    });
  }

  PullRefreshHeader _header() => switch (_appearance) {
    _Appearance.classic => PullClassicHeader(
      style: _style,
      position: _position,
    ),
    _Appearance.material => PullMaterialHeader(
      style: _style,
      position: _position,
    ),
    _Appearance.cupertino => PullCupertinoHeader(
      style: _style,
      position: _position,
    ),
    _Appearance.bezier => PullBezierHeader(style: _style, position: _position),
  };
  PullRefreshFooter _footer() => switch (_appearance) {
    _Appearance.classic => PullClassicFooter(
      style: _style,
      position: _position,
    ),
    _Appearance.material => PullMaterialFooter(
      style: _style,
      position: _position,
    ),
    _Appearance.cupertino => PullCupertinoFooter(
      style: _style,
      position: _position,
    ),
    _Appearance.bezier => PullBezierFooter(style: _style, position: _position),
  };

  Widget _item(BuildContext context, int index) => Card(
    color: Theme.of(context).colorScheme.primaryContainer,
    margin: const EdgeInsets.all(8),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          index == _items
              ? (_loads < 3 ? '继续拖动加载' : '没有更多数据')
              : '第 ${index + 1} 条数据',
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );

  Widget _list({bool primary = false}) => ListView.builder(
    scrollDirection: Axis.horizontal,
    reverse: _reverse,
    primary: primary,
    physics: const ClampingScrollPhysics(),
    itemExtent: 128,
    itemCount: _items + 1,
    itemBuilder: _item,
  );

  Widget _child() => switch (_content) {
    _Content.plain => ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: const Center(
        child: Text('普通不可滑动组件\n左右拖动刷新或加载', textAlign: TextAlign.center),
      ),
    ),
    _Content.list => _list(),
    _Content.grid => GridView.builder(
      scrollDirection: Axis.horizontal,
      reverse: _reverse,
      physics: const ClampingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 128,
      ),
      itemCount: _items + 1,
      itemBuilder: _item,
    ),
    _Content.single => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: _reverse,
      physics: const ClampingScrollPhysics(),
      child: Row(
        children: [
          for (var i = 0; i <= _items; i++)
            SizedBox(width: 128, child: _item(context, i)),
        ],
      ),
    ),
    _Content.nested => NestedScrollView(
      scrollDirection: Axis.horizontal,
      reverse: _reverse,
      physics: const ClampingScrollPhysics(),
      headerSliverBuilder: (context, _) => [
        const SliverToBoxAdapter(
          child: SizedBox(
            width: 96,
            child: ColoredBox(
              color: Colors.amber,
              child: Center(child: Text('外层区域')),
            ),
          ),
        ),
      ],
      body: _list(primary: true),
    ),
  };

  Widget _picker<T>(
    String label,
    T value,
    List<(T, String)> options,
    ValueChanged<T> change,
  ) => SizedBox(
    width: 240,
    child: Row(
      children: [
        Text('$label：'),
        Expanded(
          child: DropdownButton<T>(
            isExpanded: true,
            value: value,
            items: [
              for (final (option, title) in options)
                DropdownMenuItem(
                  value: option,
                  child: Text(title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => change(value));
            },
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final headerLeft = _reverse == _rtl;
    return Scaffold(
      appBar: AppBar(title: const Text('横向刷新加载')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 16,
                children: [
                  _picker('组件', _content, [
                    for (final item in _Content.values) (item, item.label),
                  ], (value) => _content = value),
                  _picker(
                    '外观',
                    _appearance,
                    [for (final item in _Appearance.values) (item, item.label)],
                    (value) {
                      _appearance = value;
                      _style = switch (value) {
                        _Appearance.classic => const PullClassicHeader().style,
                        _Appearance.material =>
                          const PullMaterialHeader().style,
                        _Appearance.cupertino =>
                          const PullCupertinoHeader().style,
                        _Appearance.bezier => const PullBezierHeader().style,
                      };
                    },
                  ),
                  _picker('布局', _style, [
                    for (final item in PullRefreshStyle.values)
                      (item, item.name),
                  ], (value) => _style = value),
                  _picker('指示器层级', _position, [
                    for (final item in [
                      IndicatorPosition.above,
                      IndicatorPosition.behind,
                    ])
                      (item, item.name),
                  ], (value) => _position = value),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('reverse'),
                      Switch(
                        value: _reverse,
                        onChanged: (value) => setState(() => _reverse = value),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('RTL'),
                      Switch(
                        value: _rtl,
                        onChanged: (value) => setState(() => _rtl = value),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Text('刷新次数：$_refreshes · 加载次数：$_loads · 数据条数：$_items'),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                headerLeft ? '左边界向右拖动刷新，右边界向左拖动加载。' : '右边界向左拖动刷新，左边界向右拖动加载。',
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: Directionality(
                textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(overscroll: false),
                  child: PullRefresh(
                    key: ValueKey((_content, _reverse, _rtl)),
                    scrollDirection: Axis.horizontal,
                    reverse: _reverse,
                    onRefresh: _refresh,
                    onLoad: _load,
                    hasMore: _loads < 3,
                    header: _header(),
                    footer: _footer(),
                    child: _child(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
