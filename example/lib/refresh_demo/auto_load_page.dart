import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

class AutoLoadPage extends StatefulWidget {
  const AutoLoadPage({super.key});

  @override
  State<AutoLoadPage> createState() => _AutoLoadPageState();
}

class _AutoLoadPageState extends State<AutoLoadPage> {
  final _controller = PullRefreshController();
  final _scroll = ScrollController();
  bool _enabled = true;
  double _distance = 120;
  int _items = 20;
  int _refreshes = 0;
  int _loads = 0;

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<PullRefreshResult> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() {
      _refreshes++;
      _loads = 0;
      _items = 20;
    });
    return PullRefreshResult.success;
  }

  Future<PullRefreshResult> _load() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() {
      _items += 10;
      _loads++;
    });
    return _loads < 3 ? PullRefreshResult.success : PullRefreshResult.noMore;
  }

  void _jumpNearEnd({bool atEnd = false}) {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final target = atEnd ? max : math.max(0.0, max - _distance / 2);
    if ((_scroll.offset - target).abs() < .5) {
      _scroll.jumpTo(math.max(0.0, max - _distance - 56));
    }
    _scroll.jumpTo(target);
  }

  void _resetNoMore() {
    setState(() => _loads = 0);
    _controller.resetNoMore();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('自动加载')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('开启自动加载'),
                  value: _enabled,
                  onChanged: (value) => setState(() => _enabled = value),
                ),
                Row(
                  children: [
                    const Text('距底部触发距离：'),
                    DropdownButton<double>(
                      value: _distance,
                      items: [
                        for (final distance in [0.0, 60.0, 120.0, 240.0])
                          DropdownMenuItem(
                            value: distance,
                            child: Text('${distance.toInt()} px'),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _distance = value);
                      },
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _jumpNearEnd,
                      child: const Text('接近底部'),
                    ),
                    OutlinedButton(
                      onPressed: () => _jumpNearEnd(atEnd: true),
                      child: const Text('滚到底部'),
                    ),
                    OutlinedButton(
                      onPressed: _resetNoMore,
                      child: const Text('重置 noMore'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('刷新次数：$_refreshes · 加载次数：$_loads · 数据条数：$_items'),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (_, _) => Text(
                    'Footer 状态：${_controller.footerState?.phase.name ?? "等待布局"} · ${_controller.footerState?.result.name ?? "—"}',
                  ),
                ),
                const SizedBox(height: 8),
                const Text('滚动或点击按钮接近底部即可加载，无需上拉松手。加载三次后进入 noMore；关闭后仍可手动上拉。'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: PullRefresh(
              controller: _controller,
              autoLoadDistance: _enabled ? _distance : null,
              onRefresh: _refresh,
              onLoad: _load,
              header: const PullRefreshHeader(style: PullRefreshStyle.follow),
              footer: const PullRefreshFooter(style: PullRefreshStyle.follow),
              child: ListView.builder(
                controller: _scroll,
                itemExtent: 56,
                itemCount: _items + 1,
                itemBuilder: (_, index) => index == _items
                    ? Center(
                        child: Text(
                          _loads < 3 ? '共 $_items 条，接近底部加载' : '没有更多数据，下拉刷新可重置',
                        ),
                      )
                    : ListTile(title: Text('第 ${index + 1} 条数据')),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
