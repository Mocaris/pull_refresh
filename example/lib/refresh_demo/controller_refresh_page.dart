import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

class ControllerRefreshPage extends StatefulWidget {
  const ControllerRefreshPage({super.key});

  @override
  State<ControllerRefreshPage> createState() => _ControllerRefreshPageState();
}

class _ControllerRefreshPageState extends State<ControllerRefreshPage> {
  final _controller = PullRefreshController();
  int _refreshes = 0;
  int _loads = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<PullRefreshResult> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() {
      _refreshes++;
      _loads = 0;
    });
    return PullRefreshResult.success;
  }

  Future<PullRefreshResult> _load() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return PullRefreshResult.failure;
    setState(() => _loads++);
    return _loads < 3 ? PullRefreshResult.success : PullRefreshResult.noMore;
  }

  void _resetNoMore() {
    setState(() => _loads = 0);
    _controller.resetNoMore();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Controller 控制')),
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
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _controller.callRefresh,
                      child: const Text('程序化刷新'),
                    ),
                    FilledButton(
                      onPressed: _controller.callLoad,
                      child: const Text('程序化加载'),
                    ),
                    OutlinedButton(
                      onPressed: _resetNoMore,
                      child: const Text('重置 noMore'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('刷新次数：$_refreshes · 加载次数：$_loads'),
                const SizedBox(height: 8),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (_, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Header：${_controller.headerState?.phase.name ?? "等待布局"} · ${_controller.headerState?.result.name ?? "—"}',
                      ),
                      Text(
                        'Footer：${_controller.footerState?.phase.name ?? "等待布局"} · ${_controller.footerState?.result.name ?? "—"}',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text('按钮与手势共用任务锁。加载三次后进入 noMore；刷新或重置后可继续加载。'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: PullRefresh(
              controller: _controller,
              onRefresh: _refresh,
              onLoad: _load,
              header: const PullClassicHeader(style: PullRefreshStyle.follow),
              footer: const PullClassicFooter(style: PullRefreshStyle.follow),
              child: const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    '普通不可滑动组件\n也可以下拉刷新、上拉加载。',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
