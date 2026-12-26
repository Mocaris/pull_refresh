import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

enum _Indicator {
  standard(
    '默认',
    PullClassicHeader(style: PullRefreshStyle.follow),
    PullClassicFooter(style: PullRefreshStyle.follow),
  ),
  classic('Classic', PullClassicHeader(), PullClassicFooter()),
  material('Material', PullMaterialHeader(), PullMaterialFooter()),
  cupertino('Cupertino', PullCupertinoHeader(), PullCupertinoFooter()),
  bezier('Bezier', PullBezierHeader(), PullBezierFooter()),
  bezierCircle(
    'BezierCircle',
    PullBezierCircleHeader(),
    PullBezierCircleFooter(),
  ),
  waterDrop('WaterDrop', PullWaterDropHeader(), PullWaterDropFooter()),
  waterDropMaterial(
    'WaterDropMaterial',
    PullWaterDropMaterialHeader(),
    PullWaterDropMaterialFooter(),
  ),
  phoenix('Phoenix', PullPhoenixHeader(), PullPhoenixFooter()),
  taurus('Taurus', PullTaurusHeader(), PullTaurusFooter()),
  delivery('Delivery', PullDeliveryHeader(), PullDeliveryFooter());

  const _Indicator(this.label, this.header, this.footer);

  final String label;
  final PullRefreshHeader header;
  final PullRefreshFooter footer;
}

class NestedRefreshPage extends StatefulWidget {
  const NestedRefreshPage({super.key, this.refreshInBody = false});

  final bool refreshInBody;

  @override
  State<NestedRefreshPage> createState() => _NestedRefreshPageState();
}

class _NestedRefreshPageState extends State<NestedRefreshPage> {
  int _items = 20;
  int _refreshes = 0;
  int _loads = 0;
  _Indicator _header = _Indicator.standard;
  _Indicator _footer = _Indicator.standard;

  Widget _indicatorPicker(
    String label,
    _Indicator value,
    ValueChanged<_Indicator> onChanged,
  ) => Row(
    children: [
      Text('$label：'),
      Expanded(
        child: DropdownButton<_Indicator>(
          key: ValueKey('nested-$label'),
          isExpanded: true,
          value: value,
          items: [
            for (final indicator in _Indicator.values)
              DropdownMenuItem(
                value: indicator,
                child: Text(
                  indicator.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => onChanged(value));
          },
        ),
      ),
    ],
  );

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _items = 20;
      _refreshes++;
      _loads = 0;
    });
  }

  Future<void> _load() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _items += 10;
      _loads++;
    });
  }

  Widget _buildContent(BuildContext context) {
    final body = TabBarView(
      children: [
        Builder(
          builder: (context) => CustomScrollView(
            key: const PageStorageKey('refresh-demo-list'),
            slivers: [
              SliverOverlapInjector(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                  context,
                ),
              ),
              SliverFixedExtentList(
                itemExtent: 56,
                delegate: SliverChildBuilderDelegate(
                  (context, index) => index == _items
                      ? Center(
                          child: Text(
                            _items < 40
                                ? '共 $_items 条，继续上拉加载'
                                : '共 $_items 条，没有更多数据',
                          ),
                        )
                      : ListTile(
                          leading: CircleAvatar(child: Text('${index + 1}')),
                          title: Text('第 ${index + 1} 条数据'),
                        ),
                  childCount: _items + 1,
                ),
              ),
            ],
          ),
        ),
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'NestedScrollView 中的普通组件\n\n'
              'Header 完全展开后，下拉刷新。\n'
              'Header 完全收起后，上拉加载。\n\n'
              '两个内层 Tab 共享示例数据。',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
    final view = NestedScrollView(
      floatHeaderSlivers: true,
      headerSliverBuilder: (context, innerBoxIsScrolled) => [
        SliverOverlapAbsorber(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
          sliver: SliverAppBar(
            automaticallyImplyLeading: false,
            pinned: true,
            floating: true,
            expandedHeight: 200,
            forceElevated: innerBoxIsScrolled,
            title: Text('刷新 $_refreshes 次 · 加载 $_loads 次'),
            flexibleSpace: FlexibleSpaceBar(
              background: Padding(
                padding: const EdgeInsets.fromLTRB(24, 80, 24, 60),
                child: Text(
                  widget.refreshInBody
                      ? 'PullRefresh 位于 NestedScrollView.body\n请在下方内容区域拖动。'
                      : '先滚动内层列表和外层 Header，\n到达边界后继续拖动。',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            bottom: const TabBar(
              tabs: [
                Tab(text: '长列表'),
                Tab(text: '空内容'),
              ],
            ),
          ),
        ),
      ],
      body: widget.refreshInBody
          ? PullRefresh(
              onRefresh: _refresh,
              onLoad: _load,
              header: _header.header,
              footer: _footer.footer,
              hasMore: _items < 40,
              child: body,
            )
          : body,
    );
    return DefaultTabController(
      length: 2,
      child: widget.refreshInBody
          ? view
          : PullRefresh(
              onRefresh: _refresh,
              onLoad: _load,
              header: _header.header,
              footer: _footer.footer,
              hasMore: _items < 40,
              child: view,
            ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.refreshInBody ? 'Nested 内层刷新' : 'NestedScrollView'),
    ),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: _indicatorPicker(
                    'Header',
                    _header,
                    (v) => _header = v,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _indicatorPicker(
                    'Footer',
                    _footer,
                    (v) => _footer = v,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildContent(context)),
        ],
      ),
    ),
  );
}
