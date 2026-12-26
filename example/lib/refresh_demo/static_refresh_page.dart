import 'package:flutter/material.dart';
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

const _followHeader = PullRefreshHeader(style: PullRefreshStyle.follow);
const _followFooter = PullRefreshFooter(style: PullRefreshStyle.follow);

class StaticRefreshPage extends StatefulWidget {
  const StaticRefreshPage({super.key});

  @override
  State<StaticRefreshPage> createState() => _StaticRefreshPageState();
}

class _StaticRefreshPageState extends State<StaticRefreshPage> {
  int _refreshes = 0;
  int _loads = 0;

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

  Widget _buildContent(BuildContext context) {
    return PullRefresh(
      onRefresh: _refresh,
      onLoad: _load,
      header: _followHeader,
      footer: _followFooter,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.swipe_vertical,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                '不可滑动的 Column',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text('下拉刷新，上拉加载；拉得越远，阻力越大。'),
              const SizedBox(height: 24),
              Text('刷新次数：$_refreshes'),
              Text('加载次数：$_loads'),
              Text('数据条数：${_loads * 5}'),
              const SizedBox(height: 16),
              Text(
                _loads < 3 ? '加载三次后没有更多数据' : '没有更多数据，下拉刷新可重置',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('普通组件')),
    body: SafeArea(top: false, child: _buildContent(context)),
  );
}
