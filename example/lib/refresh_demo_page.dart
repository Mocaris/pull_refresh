import 'package:flutter/material.dart';

import 'refresh_demo/auto_load_page.dart';
import 'refresh_demo/controller_refresh_page.dart';
import 'refresh_demo/custom_indicator_page.dart';
import 'refresh_demo/haptic_refresh_page.dart';
import 'refresh_demo/secondary_refresh_page.dart';
import 'refresh_demo/trigger_refresh_page.dart';
import 'refresh_demo/horizontal_refresh_page.dart';
import 'refresh_demo/nested_refresh_page.dart';
import 'refresh_demo/parameters_refresh_page.dart';
import 'refresh_demo/scrollable_refresh_page.dart';
import 'refresh_demo/static_refresh_page.dart';

class RefreshDemoPage extends StatelessWidget {
  const RefreshDemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    const examples = [
      (title: '普通组件', page: StaticRefreshPage()),
      (title: 'NestedScrollView', page: NestedRefreshPage()),
      (
        title: 'ListView',
        page: ScrollableRefreshPage(kind: ScrollExampleKind.list),
      ),
      (
        title: 'GridView',
        page: ScrollableRefreshPage(kind: ScrollExampleKind.grid),
      ),
      (
        title: 'SingleChildScrollView',
        page: ScrollableRefreshPage(kind: ScrollExampleKind.single),
      ),
      (title: 'Nested 内层刷新', page: NestedRefreshPage(refreshInBody: true)),
      (title: '自定义指示器', page: CustomIndicatorPage()),
      (title: '横向刷新加载', page: HorizontalRefreshPage()),
      (title: 'Controller 控制', page: ControllerRefreshPage()),
      (title: '独立触发配置', page: TriggerRefreshPage()),
      (title: '自动加载', page: AutoLoadPage()),
      (title: '震动反馈', page: HapticRefreshPage()),
      (title: '二楼', page: SecondaryRefreshPage()),
      (title: '参数测试', page: ParametersRefreshPage()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('刷新加载示例')),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            for (final example in examples)
              ListTile(
                title: Text(example.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (context) => example.page),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
