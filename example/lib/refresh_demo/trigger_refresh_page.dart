import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

class TriggerRefreshPage extends StatefulWidget {
  const TriggerRefreshPage({super.key});

  @override
  State<TriggerRefreshPage> createState() => _TriggerRefreshPageState();
}

class _TriggerRefreshPageState extends State<TriggerRefreshPage> {
  final _scroll = ScrollController();
  double _headerDistance = 60;
  double _footerDistance = 120;
  PullRefreshTriggerMode _headerMode = PullRefreshTriggerMode.anywhere;
  PullRefreshTriggerMode _footerMode = PullRefreshTriggerMode.anywhere;
  bool _headerWhenReach = false;
  bool _footerWhenReach = false;
  int _items = 30;
  int _refreshes = 0;
  int _loads = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<PullRefreshResult> _refresh() async {
    setState(() => _refreshes++);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() {
      _items = 30;
      _loads = 0;
    });
    return PullRefreshResult.success;
  }

  Future<PullRefreshResult> _load() async {
    setState(() => _loads++);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() => _items += 10);
    return _loads < 3 ? PullRefreshResult.success : PullRefreshResult.noMore;
  }

  Widget _distancePicker(
    String label,
    double value,
    ValueChanged<double> change,
  ) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('$label阈值：'),
      DropdownButton<double>(
        value: value,
        items: [
          for (final distance in [40.0, 60.0, 80.0, 120.0, 160.0])
            DropdownMenuItem(
              value: distance,
              child: Text('${distance.toInt()} px'),
            ),
        ],
        onChanged: (value) {
          if (value != null) setState(() => change(value));
        },
      ),
    ],
  );

  Widget _modePicker(
    String label,
    PullRefreshTriggerMode value,
    ValueChanged<PullRefreshTriggerMode> change,
  ) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('$label起点：'),
      DropdownButton<PullRefreshTriggerMode>(
        value: value,
        items: const [
          DropdownMenuItem(
            value: PullRefreshTriggerMode.anywhere,
            child: Text('任意位置'),
          ),
          DropdownMenuItem(
            value: PullRefreshTriggerMode.onEdge,
            child: Text('仅边界起点'),
          ),
        ],
        onChanged: (value) {
          if (value != null) setState(() => change(value));
        },
      ),
    ],
  );

  void _jump(double fraction) {
    if (_scroll.hasClients) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent * fraction);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('独立触发配置')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 16,
                  children: [
                    _distancePicker(
                      '刷新',
                      _headerDistance,
                      (value) => _headerDistance = value,
                    ),
                    _distancePicker(
                      '加载',
                      _footerDistance,
                      (value) => _footerDistance = value,
                    ),
                  ],
                ),
                Wrap(
                  spacing: 16,
                  children: [
                    _modePicker(
                      '刷新',
                      _headerMode,
                      (value) => _headerMode = value,
                    ),
                    _modePicker(
                      '加载',
                      _footerMode,
                      (value) => _footerMode = value,
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('刷新达到即触发'),
                      selected: _headerWhenReach,
                      onSelected: (value) =>
                          setState(() => _headerWhenReach = value),
                    ),
                    FilterChip(
                      label: const Text('加载达到即触发'),
                      selected: _footerWhenReach,
                      onSelected: (value) =>
                          setState(() => _footerWhenReach = value),
                    ),
                  ],
                ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: () => _jump(0),
                      child: const Text('回到顶部'),
                    ),
                    TextButton(
                      onPressed: () => _jump(.5),
                      child: const Text('移到中部'),
                    ),
                    TextButton(
                      onPressed: () => _jump(1),
                      child: const Text('滚到底部'),
                    ),
                  ],
                ),
                Text('刷新次数：$_refreshes · 加载次数：$_loads'),
                const SizedBox(height: 8),
                const Text('从列表内部连续拖到边界，比较起点限制；保持手指按住，观察达到即触发。未开启时松手执行。'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: PullRefresh(
              onRefresh: _refresh,
              onLoad: _load,
              header: PullRefreshHeader(
                style: PullRefreshStyle.follow,
                triggerDistance: _headerDistance,
                triggerMode: _headerMode,
                triggerWhenReach: _headerWhenReach,
              ),
              footer: PullRefreshFooter(
                style: PullRefreshStyle.follow,
                triggerDistance: _footerDistance,
                triggerMode: _footerMode,
                triggerWhenReach: _footerWhenReach,
              ),
              child: ListView.builder(
                controller: _scroll,
                itemExtent: 56,
                itemCount: _items + 1,
                itemBuilder: (_, index) => index == _items
                    ? Center(
                        child: Text(
                          _loads < 3 ? '共 $_items 条，继续上拉加载' : '没有更多数据，下拉刷新可重置',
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
