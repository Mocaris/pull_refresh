import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

const _followHeader = PullClassicHeader(style: PullRefreshStyle.follow);
const _followFooter = PullClassicFooter(style: PullRefreshStyle.follow);

enum ScrollExampleKind { list, grid, single }

class ScrollableRefreshPage extends StatefulWidget {
  const ScrollableRefreshPage({super.key, required this.kind});

  final ScrollExampleKind kind;

  @override
  State<ScrollableRefreshPage> createState() => _ScrollableRefreshPageState();
}

class _ScrollableRefreshPageState extends State<ScrollableRefreshPage> {
  int _items = 20;
  int _refreshes = 0;
  int _loads = 0;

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

  Widget _buildItem(BuildContext context, int index) {
    return index == _items
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _items < 40 ? '共 $_items 条，继续上拉加载' : '共 $_items 条，没有更多数据',
                textAlign: TextAlign.center,
              ),
            ),
          )
        : ListTile(title: Text('第 ${index + 1} 条数据'));
  }

  Widget _buildScrollable() {
    final key = PageStorageKey(widget.kind);
    return switch (widget.kind) {
      ScrollExampleKind.list => ListView.builder(
        key: key,
        itemExtent: 72,
        itemCount: _items + 1,
        itemBuilder: _buildItem,
      ),
      ScrollExampleKind.grid => GridView.builder(
        key: key,
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisExtent: 88,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: _items + 1,
        itemBuilder: _buildItem,
      ),
      ScrollExampleKind.single => SingleChildScrollView(
        key: key,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index <= _items; index++)
              SizedBox(height: 72, child: _buildItem(context, index)),
          ],
        ),
      ),
    };
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Wrap(
                spacing: 16,
                children: [
                  Text('刷新次数：$_refreshes'),
                  Text('加载次数：$_loads'),
                  Text('数据条数：$_items'),
                ],
              ),
              const SizedBox(height: 8),
              const Text('先滚动到顶部或底部，再继续拖动。'),
            ],
          ),
        ),
        Expanded(
          child: PullRefresh(
            onRefresh: _refresh,
            onLoad: _load,
            header: _followHeader,
            footer: _followFooter,
            hasMore: _items < 40,
            child: _buildScrollable(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(switch (widget.kind) {
        ScrollExampleKind.list => 'ListView',
        ScrollExampleKind.grid => 'GridView',
        ScrollExampleKind.single => 'SingleChildScrollView',
      }),
    ),
    body: SafeArea(top: false, child: _buildContent(context)),
  );
}
