# pull_refresh_plus

通过原始手势实现下拉刷新、上拉加载，不依赖 EasyRefresh 或 SmartRefresher。

```dart
import 'package:pull_refresh_plus/pull_refresh_plus.dart';

PullRefresh(
  onRefresh: () async {
    await reload();
    return PullRefreshResult.success;
  },
  onLoad: () async {
    final hasNextPage = await loadNextPage();
    return hasNextPage
        ? PullRefreshResult.success
        : PullRefreshResult.noMore;
  },
  child: const Center(child: Text('空页面')),
)
```

`child` 可以是普通 Widget、ListView、CustomScrollView 或 NestedScrollView。
回调为空时禁用对应方向。回调支持同步返回或 Future：`PullRefreshResult.success` 表示成功，
`failure` 表示业务失败，`onLoad` 还可以返回 `noMore`。原有 void / `Future<void>` 回调继续兼容，
未返回结果及其他旧返回值按成功处理。`onRefresh` 返回 `noMore` 按失败处理。
回调的推荐返回值为 `PullRefreshResult` 或 void/null，以及对应的 Future。
开发模式下，返回 bool、数字、字符串或其他非结果值会通过 `debugPrint` 提示回调名称与
返回类型；不打印返回数据、不抛异常，也不改变旧返回值按成功处理的兼容行为。
例如返回 `false` 仍视为成功，业务失败应显式返回 `PullRefreshResult.failure`。
`onRefresh` 返回 `noMore` 也会提示仅加载支持该结果。发布模式不输出这些诊断。
`PullRefreshResult.none` 表示无结果，指示器状态的 `result` 默认及重置后均为 `none`。
显式返回 `none` 不显示成功或失败，仍执行结束钩子及回落；不会清除内部 noMore。
开始和执行阶段的 result 为 none，结果和结束阶段暴露本次结果；普通结果回落完成后恢复 none，
加载返回的 noMore 持续保留，直到成功刷新或重置。仅 `hasMore: false` 不产生任务结果。
显式返回 `failure` 不报告异常；未捕获的异常会报告给 Flutter 错误处理器并进入失败状态。
任务完成后按指示器的结果停留时间、结束动画和回落流程收起；刷新和加载共用任务锁。

加载返回 `noMore` 后持续禁用加载，普通页面重建不会清除该状态。
刷新任务成功会清除内部 noMore；刷新失败或抛异常时保留。
`hasMore: false` 始终禁用加载，即使刷新成功也不会覆盖它；将 `hasMore` 从 false 改为 true
可以显式清除内部 noMore。保持 `hasMore: true` 重建页面不会清除加载返回的 noMore。

## 子树默认配置与文案

```dart
PullRefreshConfiguration(
  header: const PullClassicHeader(),
  footer: const PullClassicFooter(),
  physics: const PullRefreshPhysics(dragFactor: .45),
  labelBuilder: (state) => switch (state.phase) {
    PullRefreshPhase.processing =>
      state.isHeader ? 'Refreshing…' : 'Loading…',
    _ => null, // 其他阶段沿用 state.defaultLabel。
  },
  refreshSemanticLabel: 'Refresh',
  loadSemanticLabel: 'Load more',
  child: app,
)
```

配置可放在应用或页面子树上，不使用可变的全局默认值。Header、Footer、physics、secondaryHeader
的优先级为：PullRefresh 显式参数 → 最近的 PullRefreshConfiguration → 包默认值。
显式传入 `const PullRefreshHeader()` 或 `const PullRefreshPhysics()` 也会覆盖子树配置。
不提供配置时保持原有默认卡片、fixed 运动和物理参数。
PullRefresh 的公开 header/footer/physics 字段保留非空类型，表示构造时的显式值或包默认值；
继承值在 State 中解析，构造字段不会反映子树配置。
嵌套配置整体替换外层默认配置，未设置的字段恢复包默认值；兄弟子树不会互相影响。
回调、Controller、hasMore、自动加载开关、方向和触发阈值继续由具体 PullRefresh 管理。

`labelBuilder`、`refreshSemanticLabel`、`loadSemanticLabel` 也可在 PullRefresh 上覆盖。
labelBuilder 返回 null 时回退到 `state.defaultLabel`；读取原始文案使用 `state.defaultLabel`，
不要在 builder 中读取 `state.label`，以免递归。返回空字符串可以隐藏使用该标签的文字。
该配置只改变状态标签和已使用标签的外观，不给 Material、场景等指示器额外添加结果文案。
未安装本地化 delegate 时标签和无障碍名称保持原有中文；安装后自动使用对应语言，可继续用
labelBuilder、`refreshSemanticLabel`、`loadSemanticLabel` 覆盖单个页面或单个角色。

### 内置本地化

`PullRefreshLocalizations` 内置 `en`、`zh` 全部阶段、结果、方向标签和两个无障碍操作名称；
在 MaterialApp 注册 delegate 即可，不需要 labelBuilder：

```dart
MaterialApp(
  localizationsDelegates: const [
    PullRefreshLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
  ],
  supportedLocales: PullRefreshLocalizations.supportedLocales,
  home: PullRefresh(onRefresh: reload, child: content),
)
```

`state.defaultLabel` 在安装 delegate 后返回当前语言文案，否则返回中文。语言切换在空闲时
触发重建并更新 Controller 快照；进行中的手势/任务沿用本次操作开始时的语言快照。
`refreshSemanticLabel` / `loadSemanticLabel` 未显式设置时跟随本地化。

空闲时配置更新会更新指示器和 Controller 快照，不重置 noMore 或列表状态。
手势、任务及回落使用开始时的 Header/Footer、物理参数和 labelBuilder，
配置更新在本次操作收回后生效；下一次操作使用最新配置。

## Controller 与状态监听

```dart
final controller = PullRefreshController();

PullRefresh(
  controller: controller,
  onRefresh: reload,
  onLoad: loadNextPage,
  child: content,
);

await controller.callRefresh();
await controller.callLoad();
controller.resetNoMore();
await controller.openHeaderSecondary();
await controller.closeHeaderSecondary();
controller.addListener(() {
  final header = controller.headerState;
  final footer = controller.footerState;
  // 根据 phase、result、noMore 和 visualOffset 更新外部指示器。
});
// 页面销毁时由持有方调用 controller.dispose()。
```

一个 Controller 只能绑定一个 PullRefresh；未绑定时触发方法不执行任务。
程序化触发与手势共用任务锁，Future 等待任务、结果动画和内容回落结束。
`resetNoMore()` 清除内部加载锁并将 Footer 的 noMore 结果重置为 none，
不覆盖 `hasMore: false`，也不主动执行加载。
`headerState` / `footerState` 在首次布局后可读；解绑后为 null。
生命周期变化同步发布，拖动和动画状态按帧发布，重复快照不再次通知。

开启 `controlFinishRefresh` / `controlFinishLoad` 后，回调返回值被忽略，任务停留在
processing 直到显式调用对应 finish 方法。`finishRefresh([result])` / `finishLoad([result])`
默认 success，可传 failure 或（仅 load）noMore；回调仍被 await（异常照常进入 failure），
结果完全由 finish 提供。未运行受控任务时调用 finish 为空操作；组件销毁会以 none
结束挂起的受控任务，避免任务锁死。

```dart
final controller = PullRefreshController(
  controlFinishRefresh: true,
  controlFinishLoad: true,
);

PullRefresh(
  controller: controller,
  onRefresh: () async {
    await reload();
    controller.finishRefresh(); // 失败用 finishRefresh(PullRefreshResult.failure)
  },
  onLoad: () async {
    await loadNextPage();
    controller.finishLoad(PullRefreshResult.noMore);
  },
  child: content,
)
```

## 初始刷新

`initialRefresh: true` 在首帧后自动执行一次 onRefresh，用于进入页面即拉取数据；
onRefresh 为 null 时忽略，重建不会重复触发。结果处理、任务锁与手势刷新一致。

```dart
PullRefresh(
  initialRefresh: true,
  onRefresh: () async {
    await reload();
    return PullRefreshResult.success;
  },
  child: content,
)
```

`openHeaderSecondary()` / `closeHeaderSecondary()` 仅在有 `secondaryHeader` 时生效；
打开/关闭分别等待动画结束，刷新或加载任务占用时忽略打开请求。

## 二楼（Header）

```dart
PullRefresh(
  onRefresh: reload,
  header: const PullClassicHeader(),
  secondaryHeader: PullRefreshSecondary(
    triggerDistance: 160,
    extent: 320, // 省略时使用视口主轴尺寸
    closeTriggerDistance: 70,
    builder: (context, state) => switch (state.phase) {
      PullRefreshSecondaryPhase.armed => const Center(child: Text('松开进入二楼')),
      _ => const Center(child: Text('二楼页面')),
    },
  ),
  child: content,
)
```

Header 下拉超过 `triggerDistance`（手指距离，含安全区，需大于普通刷新阈值）松手进入二楼，
不再触发普通 onRefresh；普通阈值到二楼阈值之间松手仍正常刷新（未提供 `onRefresh` 时仅回弹）。
`triggerWhenReach: true` 不能与二楼同时使用（断言）。只配置 `secondaryHeader` 而不提供
`onRefresh` 时仍可通过下拉进入二楼。二楼配置同样支持 `PullRefreshConfiguration.secondaryHeader`
子树继承，并被本次手势的快照固定。

`PullRefreshSecondaryState` 提供 `phase`（idle / armed / opening / open / closing）、
`offset`、`extent`、`axisDirection`、`viewportDimension`、`progress` 和 `willClose`。
`willClose` 等价于 `phase == closing`：除了关闭动画，拖动回缩达到 `closeTriggerDistance`
但尚未松手时也会进入 `closing`，方便 builder 实时显示「松手关闭」提示；回拖到阈值内会恢复
`open`。二楼面板按 Header 的物理边缘绘制（支持纵向/横向、reverse 和 RTL），`armed` 阶段按
当前阻尼位移预览，松手后弹簧展开到 `extent`（默认视口尺寸）。打开后面板占据 Header 边缘的
`extent` 区域（默认覆盖整个视口）并拦截下层 child；沿主轴拖动可回缩面板，松手时回缩达到
`closeTriggerDistance` 关闭，否则弹回完全打开。

面板内容可自由组合控件：按钮/点击仍正常透传给面板自身；面板内同轴 `Scrollable` 拖动交给
内部滚动，不会关闭二楼；自定义拖动区域可用 `PullRefreshIgnore` 排除关闭手势，剩余区域仍可
拖动关闭。打开时下层内容通过 `IgnorePointer`、`ExcludeSemantics` 和 `ExcludeFocus` 同时屏蔽
触摸、语义和键盘焦点。系统返回键/AppBar 返回会先关闭已打开/正在打开的二楼，再次返回才离开
当前路由；后台动画期间关闭请求会打断动画直接收起。

二楼仅作用于 Header（Footer 不参与）；无论打开、动画中或关闭中都不接受新的刷新/加载任务。
未配置 `secondaryHeader` 或没有活动状态时打开请求为空操作；`openHeaderSecondary()` 支持从 `idle`
打开或从 `closing` 打断关闭动画重新展开；`closeHeaderSecondary()` 支持 `open`、`opening`
（打断展开直接关闭）、拖动 `closing`（回缩中松手前取消）和 `armed` 状态；刷新或加载任务
占用时打开请求被忽略。

## 指示器位置与运动样式

`IndicatorPosition` 表示指示器的布局层级，`PullRefreshStyle` 表示指示器和内容的运动方式，
两者独立配置。原 `PullRefreshPosition` 已更名为 `IndicatorPosition`，调用处需替换枚举名称：

| position | 布局方式 |
| --- | --- |
| `above` | 指示器绘制在 child 上面 |
| `behind` | 指示器绘制在 child 下面，按拉动揭开区域裁剪 |
| `custom` | 不在容器内构建指示器，通过 Controller 状态在外部绘制 |

`position` 默认是 `IndicatorPosition.above`；style / processingStyle 决定运动与内容位移。
原 `PullRefreshStyle.behind` 已移除，使用 `position: IndicatorPosition.behind` 与
`style: PullRefreshStyle.follow` 组合，保留先揭开、完全显示后跟随的效果。
后景布局将指示器位置限制在边缘内，并按实际揭开区域裁剪；运动方式切换不会改变布局层级。
后景指示器需要内容移动才能揭开；fixed 保持内容原位，可能被不透明 child 遮住。
custom 仍执行触发、任务和生命周期钩子，内容位移继续由 style 控制。
当前未实现 locator 和 Sliver 占位。

## 独立触发与自动加载

```dart
PullRefresh(
  controller: controller,
  header: const PullClassicHeader(
    triggerDistance: 70,
    triggerMode: PullRefreshTriggerMode.onEdge,
    triggerWhenReach: true,
  ),
  footer: const PullClassicFooter(triggerDistance: 100),
  autoLoadDistance: 120,
  onRefresh: reload,
  onLoad: loadNextPage,
  child: content,
)
```

两端 `triggerDistance` 分别覆盖容器阈值；未设置时沿用容器的 80 像素默认值。
阈值按边界外手指距离计算，排除触摸识别距离，并加上该端实际安全区距离。
`anywhere` 允许从列表内部连续滑到边界后继续拉动；`onEdge` 要求按下时整条
同轴滚动链已处于对应边界，静态组件也可使用。
`triggerWhenReach` 在达到阈值时立即执行，默认仍为松手执行；同一手势只执行一次。

`autoLoadDistance` 默认为 null，保持原有手势行为。启用后检查当前可见的同轴滚动链，
距离终点不超过该值时自动加载，包括惯性与程序化滚动；普通静态 child 不自动加载。
短列表可以首次自动加载；同一边界进入且内容长度不变时只执行一次，失败也不连续重试。
离开触发区、内容长度变化或显式重置后重新允许触发。手动加载与自动加载共用边界状态。
自动加载与手势、Controller 共用回调、开始/结束钩子、任务锁和 noMore 锁。
NestedScrollView 检查当前内层及祖先滚动链，外层到达终点不单独触发；
同轴嵌套 PullRefresh 只由最近的容器处理，隐藏组件不参与。

## 触觉反馈

`PullRefreshIndicator.haptic` 在用户拖动达到该端触发阈值时触发一次震动，默认 `none`。
Header/Footer 独立配置，随 `PullRefreshConfiguration` 子树继承，也随本次手势的配置快照固定。
可用值与 Flutter `HapticFeedback` 对应：

| 值 | 调用 |
| --- | --- |
| `none` | 不震动（默认） |
| `selectionClick` | `HapticFeedback.selectionClick` |
| `lightImpact` | `HapticFeedback.lightImpact` |
| `mediumImpact` | `HapticFeedback.mediumImpact` |
| `heavyImpact` | `HapticFeedback.heavyImpact` |
| `vibrate` | `HapticFeedback.vibrate` |

```dart
PullRefresh(
  header: const PullClassicHeader(haptic: PullRefreshHaptic.mediumImpact),
  footer: const PullClassicFooter(haptic: PullRefreshHaptic.lightImpact),
  onRefresh: reload,
  onLoad: loadNextPage,
  child: content,
)
```

阈值沿用该端的触发距离（含独立 `triggerDistance` 与安全区修正）。同一次停留在阈值以上只触发一次，
回落到阈值以下后再次越过会重新触发。默认松手触发时在越过阈值（armed）即震动；`triggerWhenReach: true`
时在同一时刻触发任务并震动。程序化 `callRefresh`/`callLoad`、`initialRefresh`、自动加载和无障碍操作不震动；
无回调、`hasMore: false` 或 noMore 锁定的加载端拉过阈值也不震动。所有内置外观类均转发 `haptic`。

## 安全区与物理参数

所有指示器支持 `safeArea`（默认 true）。安全区按轴向、reverse 和 RTL 选择物理边缘，
用于指示器位置与阈值修正；与 Nested overlap 取较大值，避免重复叠加。
已通过 SafeArea 或 Scaffold 消耗的 MediaQuery padding 不会再次添加。
状态提供 `safeOffset` 和 `viewportDimension`，供自定义外观使用。

```dart
PullRefresh(
  physics: const PullRefreshPhysics(
    dragFactor: .52,
    maxOverOffset: 160,
    spring: SpringDescription(mass: .5, stiffness: 100, damping: 16),
  ),
  onRefresh: reload,
  child: content,
)
```

参数只作用于 PullRefresh 的内容平移和指示器位移，不替换 child 的 ScrollPhysics。
child 自身的原生越界仍由它的 ScrollPhysics 决定，不受这里的最大位移限制。
默认保留既有阻尼和回弹；`dragFactor` 调整拉动比例，`spring` 调整回弹，
`maxOverOffset` 限制拖动、停留及弹簧动画的视觉位移，不改变手指触发阈值。
`headerMaxOverOffset` / `footerMaxOverOffset` 可分别覆盖刷新端和加载端的最大视觉位移，
未设置时沿用 `maxOverOffset`。限制小于指示器 extent 时，跟随式指示器可能只能部分露出。

## 手势归属

同轴嵌套多个 PullRefresh 时，命中的内层负责刷新加载；外层仍可处理内层区域之外的手势。
普通同向拖动、Pan、Scale 和内置多指拖动区域优先交给子组件；点击和不同轴拖动不会阻止刷新。
Scrollable 自身的拖动识别器继续参与滚动链，支持滚动到边界后连续下拉或上拉。
边界判断使用 `physics.shouldAcceptUserOffset`，不接受用户滚动的组件不会因剩余范围阻止刷新。

自定义识别器子类或原始 Listener 交互区域，请用 `PullRefreshIgnore` 显式排除；
自动判断采用命中区域的标准识别器配置，不依赖 Flutter 私有手势竞争状态。

```dart
PullRefresh(
  onRefresh: reload,
  child: Column(children: [
    PullRefreshIgnore(child: customDragControl),
    Expanded(child: content),
  ]),
)
```

排除区域只影响命中的区域；不影响普通点击、相邻组件或语义刷新操作。

## 横向刷新加载

```dart
PullRefresh(
  scrollDirection: Axis.horizontal,
  reverse: false,
  onRefresh: reload,
  onLoad: loadNextPage,
  header: const PullClassicHeader(style: PullRefreshStyle.follow),
  footer: const PullClassicFooter(style: PullRefreshStyle.follow),
  child: ListView.builder(
    scrollDirection: Axis.horizontal,
    reverse: false,
    itemCount: items.length,
    itemBuilder: buildItem,
  ),
)
```

`scrollDirection` 默认纵向，与 child 的轴向一致；`reverse` 默认 false。
Header 对应组件配置的滚动起点，Footer 对应终点。在 LTR、reverse=false 时，
左边界右拉刷新、右边界左拉加载；reverse=true 或 RTL 会交换物理边缘，两者同时设置则恢复。
不自动推断任意深度 child 的方向，需要在 PullRefresh 和滚动组件上配置一致。
默认纵向调用保持顶部刷新、底部加载；显式 reverse=true 时 Header 改在底部。

普通组件、横向 ListView / GridView / SingleChildScrollView 和同向 NestedScrollView
都使用同一套边界与阻尼处理。不同轴的 Scrollable 不参与当前刷新链。
三种 PullRefreshStyle 均按主轴布局，extent 在横向表示宽度；内容、文字不会整体旋转。
自定义 builder 可读取 state.axis、state.axisDirection、state.axisVector，适配左右布局。
Classic、Material、Cupertino、Bezier、BezierCircle、WaterDrop、WaterDropMaterial
已适配横向；Phoenix、Taurus、Delivery 保留上游场景的纵向限制，横向使用会触发断言。

## 自定义 Header / Footer

`header`、`footer` 分别使用 `PullRefreshHeader`、`PullRefreshFooter`，不依赖第三方库的 Widget。
两者继承公共配置 `PullRefreshIndicator`；原有通用 builder 用法仍可使用。
builder 接收 `PullRefreshIndicatorState`：`isHeader`、`axis`、`axisDirection`、`axisVector`、`phase`、`result`、`noMore`、`offset`、
`visualOffset`、`releaseOffset`、`velocity`、`triggerDistance`、`progress`（0～1）和默认中文 `label`。
配置 labelBuilder 后 `label` 使用自定义文案，`defaultLabel` 始终保留原有中文状态标签。

```dart
PullRefresh(
  onRefresh: reload,
  onLoad: loadNextPage,
  hasMore: hasMore,
  header: PullRefreshHeader(
    style: PullRefreshStyle.follow,
    processingStyle: PullRefreshStyle.fixed,
    extent: 64,
    completeDuration: const Duration(milliseconds: 400),
    builder: (context, state) => ColoredBox(
      color: Colors.lightBlueAccent,
      child: Center(child: Text('${state.label} · ${state.progress}')),
    ),
  ),
  footer: PullRefreshFooter(
    style: PullRefreshStyle.follow,
    position: IndicatorPosition.behind,
    processingStyle: PullRefreshStyle.fixed,
    visibility: PullRefreshVisibility.always,
    builder: (context, state) => Center(child: Text(state.label)),
  ),
  child: const Center(child: Text('空页面')),
)
```

### 内置外观

每种外观分别提供 Header 和 Footer：前者继承 `PullRefreshHeader`，后者继承
`PullRefreshFooter`。角色类分别位于 `lib/src/header` 和 `lib/src/footer`，支持原有的
`style`、`processingStyle`、`visibility`、`extent`、`completeDuration` 和生命周期回调。
可分别设置 `color`，波浪、水滴和 Material 类还可设置 `backgroundColor`；
Phoenix、Taurus、Delivery 使用 `skyColor`，默认执行高度分别为100、100、150；绘制区随实际拉动空间变化。
Phoenix、Taurus 默认蓝色天空，Delivery 默认透明天空，与原版一致。

| 类 | 默认运动 | 外观与指示器自身的动画 |
| --- | --- | --- |
| `PullClassicHeader` / `PullClassicFooter` | follow | 经典箭头达到阈值后旋转，执行时显示进度圈和状态文字 |
| `PullMaterialHeader` / `PullMaterialFooter` | fixed | Material 悬浮圆盘从边缘进入，揭开进度弧；松手归位后转动，完成时缩小 |
| `PullCupertinoHeader` / `PullCupertinoFooter` | follow | 苹果刻度按进度揭开，达到阈值即转动，完成后随回落空间缩小 |
| `PullBezierHeader` / `PullBezierFooter` | follow | 七个小球在300ms内合并为沙漏；偏移波浪回弹，完成时扩散裁剪 |
| `PullBezierCircleHeader` / `PullBezierCircleFooter` | follow | 执行时圆球从波浪分离，完成后扩环500ms、落球300ms |
| `PullWaterDropHeader` / `PullWaterDropFooter` | unFollow | 原版水滴几何，释放时按拉伸量收缩并渐隐，随后显示平台进度圈和结果 |
| `PullWaterDropMaterialHeader` / `PullWaterDropMaterialFooter` | fixed | 拉动时显示曲线与圆盘，释放后牵引归位550ms，完成缩小300ms |
| `PullPhoenixHeader` / `PullPhoenixFooter` | follow | 原版城市与太阳几何，按距离缩放；1000ms太阳旋转，结果停留结束后停止 |
| `PullTaurusHeader` / `PullTaurusFooter` | follow | 三角摆动逐周期变号，随机风线每1000ms更新，250ms飞机退场 |
| `PullDeliveryHeader` / `PullDeliveryFooter` | follow | 200ms合并、1600ms运动与16px漂浮，分层云速和500ms退场 |

Classic、Cupertino 默认随内容拉开空间；显式设置 style 和 processingStyle 仍可覆盖默认运动。
自定义指示器及横向示例切换外观时同步选择该风格的默认运动，随后可以独立修改布局选项。

```dart
PullRefresh(
  onRefresh: reload,
  onLoad: loadNextPage,
  header: const PullMaterialHeader(style: PullRefreshStyle.fixed),
  footer: const PullClassicFooter(style: PullRefreshStyle.follow),
  child: const Center(child: Text('空页面')),
)
```

内置风格不替换现有默认卡片或自定义 builder。结果展示由各风格决定：
Classic、WaterDrop 保留图标和状态文字；Material / WaterDropMaterial 缩小圆盘；
Cupertino 随回落空间缩小活动刻度；Bezier 扩散裁剪背景、BezierCircle 扩环后落球；
Phoenix 在结果停留结束后停止太阳时钟并随布局回落；Taurus、Delivery 分别使用250、500毫秒场景退场，不叠加通用结果文案或图标。
Material、Cupertino 的没有更多数据状态使用各自的收纳箱图标；非文字风格通过
Semantics 保留状态说明，供屏幕阅读器读取。Material、Cupertino 默认不额外停留，Bezier 默认结果停留300毫秒，BezierCircle、WaterDropMaterial 默认无额外停留，WaterDrop 默认停留600毫秒，Phoenix 默认1000毫秒、Taurus 默认250毫秒、Delivery 默认100毫秒；其他内置风格
结果默认停留 400 毫秒，可通过 `completeDuration` 修改。
所有布局仍不添加淡入淡出；WaterDrop 的水滴渐隐、Delivery 的云层渐隐均由指示器自身实现，箭头、刻度、形变和位移动画也由各指示器实现。
这些风格参考上游外观，并适配当前项目的对称 Header/Footer 和任务生命周期。
Material、Cupertino 的主要视觉动画已有原生对照；Bezier、BezierCircle、WaterDrop、WaterDropMaterial
及Phoenix、Taurus、Delivery已移植原版绘制和完整视觉阶段，并加入原版像素对照。
Classic 仍有未移植的原版选项与切换效果，各风格差异和核对范围见 [ANIMATION_AUDIT.md](ANIMATION_AUDIT.md)。
未复制上游的滚动控制系统、sliver 和全部可配置项；控制器与物理参数仍由当前手势架构实现。
Bezier、BezierCircle 默认使用 follow 和100像素执行基准，绘制区随拉动空间伸展，
对应 EasyRefresh 的 above 前景层级；WaterDropMaterial 默认fixed、extent80、绘制区100。
WaterDrop 默认unFollow、extent60：拉伸量为实际视觉距离减44并限制在0至50；
收缩基准400毫秒，实际时长为400×拉伸量/50，水滴自身渐隐固定400毫秒。
收缩完成才启动任务；iOS采用25像素Cupertino进度圈，其他平台使用Material进度圈。
结果保留原版灰色图标与文字、600毫秒停留，不额外添加结束动画。
Phoenix、Taurus、Delivery 默认follow；各自控制器分别维护旋转、逐周期风线与摆动、合并和云层运动。
公共 scene_indicator_view 直接使用 PullRefreshPhase，将回落投影到场景收尾动画，不另设生命周期枚举、结果计时器或结果文案。
Delivery 的结束钩子在默认100ms停留后等待500ms，让云层完成渐隐和气球完成退场，再回落；
ready/processing保持同一连续时钟。取消和新一轮拉动会立即停止旧动画并恢复拉动布局。
示例页切换外观时会恢复该风格默认布局，仍可手动选择其他布局。
BezierCircle 的结束钩子等待800毫秒，WaterDropMaterial 开始/结束钩子分别等待550/300毫秒；
任务锁覆盖这些动画，系统关闭动画时跳过等待。

原来的 `Pull*Indicator` 风格类改为 `Pull*Header` / `Pull*Footer`，调用方需要按角色替换类名。
来源、适配范围和版权见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

Material 的默认 `fixed` 外观参照当前项目 Flutter SDK 的 `RefreshIndicator`：
圆盘保持原尺寸，进度弧随拖动逐渐显现，不额外旋转圆盘。
以当前 `triggerDistance` 为触发距离，允许拖动至 1.5 倍进度；松手后用 150 毫秒归位，
再执行刷新或加载。取消时用 200 毫秒退回边缘；任务完成后原位缩小 200 毫秒，
不默认增加结果停留。`onStart` / `onEnd` 继续可用，动画期间任务锁保持。
默认 `extent` 为 89（49 像素圆盘区域加 40 像素停留偏移），自定义 extent 会调整停留位置。
选择 follow / unFollow 时仍由对应布局控制位移；仅 fixed 使用上述内部进入和归位位移。
横向和反向场景按对应边缘计算，系统关闭动画时跳过等待和过渡。

Cupertino 外观参照当前项目 Flutter SDK 的 `CupertinoSliverRefreshControl`：
刻度半径为 14，距对应边缘 16；拖动时按触发进度揭开刻度，前 35% 进度使用原生的
easeInOut 透明度曲线。达到阈值立即转动，任务仍按 PullRefresh 的松手规则触发。
默认 follow，执行停留 extent 为 60，绘制画布随实际拉动空间变化，刻度距画布边缘保持16。
任务完成后半径按 `visualOffset / triggerDistance` 缩小，
回落空间不超过触发距离的 10% 时停止显示，不额外添加定时动画或默认结果停留。
取消时保留松手帧的刻度进度，再随回落距离减少；fixed 内容保持原位，其他布局继续控制位移。
`processing` 显示模式也保留完成后的回落展示，系统关闭动画时停止转动并跳过布局过渡。

### 指示器策略与生命周期

`PullRefreshIndicator` 是配置和外观策略对象，可以继续使用 `builder`，也可以继承它，
覆盖 `build(context, state)` 返回自己的 StatefulWidget。
状态数据、生命周期调度和布局分别由不同模块管理，指示器动画可以由业务自己的
AnimationController 驱动。

库不添加透明度或图标切换动画。显示与隐藏的外观动画由指示器子类在 `build`、
`onStart`、`onEnd` 中定义；布局只管理位置、层级、裁剪和内容位移。

```dart
class ScaleHeader extends PullRefreshHeader {
  const ScaleHeader(this.animation)
      : super(style: PullRefreshStyle.follow,
              completeDuration: const Duration(milliseconds: 400));

  final AnimationController animation;

  @override
  Future<void> onStart(PullRefreshIndicatorState state) =>
      animation.forward(from: 0).orCancel;

  @override
  Future<void> onEnd(PullRefreshIndicatorState state) =>
      animation.reverse(from: 1).orCancel;

  @override
  Widget build(BuildContext context, PullRefreshIndicatorState state) {
    final pulling = state.phase == PullRefreshPhase.idle ||
        state.phase == PullRefreshPhase.drag || state.phase == PullRefreshPhase.armed ||
        (state.phase == PullRefreshPhase.retracting && state.result == PullRefreshResult.none);
    return ScaleTransition(
      scale: Tween<double>(begin: .85, end: 1).animate(
        pulling ? const AlwaysStoppedAnimation<double>(1) : animation),
      child: Center(child: Text(state.label)),
    );
  }
}
```

`onStart`、`onEnd` 接收状态快照，可返回同步结果或 Future；原有构造回调仍可使用。
AnimationController 由父页面 State 创建和销毁，示例见 `CustomIndicatorPage` 的指示器子类。
执行顺序如下：

```text
达到阈值并松手 → ready / onStart
             → processing / onRefresh 或 onLoad
             → success、failure、noMore / completeDuration
             → onEnd
             → 回落 → idle
```

开始钩子完成后才调用业务任务，结果停留结束后才调用结束钩子，结束钩子完成后才回落。
结束钩子会等待ending阶段帧提交，以读取任务引起的 hasMore 更新和对应的 noMore 状态。
全过程共享刷新/加载锁；取消手势或松手未达阈值时不调用钩子。
开始钩子失败会报告 Flutter 错误、跳过业务任务，并以 failure 状态调用结束钩子；
业务失败同样进入 failure；结束钩子失败会报告错误并继续释放锁和回落。

Header/Footer、方向、触发距离、物理参数、labelBuilder 和回调在本次手势开始时固定，保留到任务及回落完成；
语义操作在调用时固定配置。页面重建不会让旧钩子、旧动画混用新尺寸或新布局。
新操作使用最新配置，回落可以被新操作打断；手势松开前移除回调或设置hasMore=false仍会取消相应任务。
hasMore始终实时更新，不被冻结；加载可用性同时取决于hasMore与回调返回的持久noMore状态。

`phase` 是唯一的生命周期状态，`result` 表达任务结果，`noMore` 表达 Footer 持续的加载锁：
`idle → drag → armed → ready → processing → result → ending → retracting → idle`。
取消或未达到阈值会直接进入 retracting；任务失败保留failure结果并完成结束、回落阶段。
自定义指示器可以依据phase开始结束动画，重新挂载时也能直接读取当前阶段。
任务锁覆盖ready至ending，retracting允许新操作；各指示器仍自行管理外观动画控制器。
组件销毁后停止后续步骤，不再调用任务、结束钩子或更新页面。
外部 Future 不会被主动取消，动画调用建议使用 `.orCancel`，并由所属 State 销毁控制器。
系统关闭动画时，钩子仍会执行，业务应自行跳过动画，以保留钩子中的业务清理操作。

`PullRefreshMode` 及 `state.mode` 已移除。原 idle/drag/armed/ready/processing 判断改为读取
`state.phase`，success/failure 判断改为读取 `state.result`，无更多数据展示读取 `state.noMore`。
手动构造状态时分别传入 phase 和 result，phase 默认 idle，result 默认 none。
noMore 手势同样发布 drag/armed/retracting，持续加载锁不会覆盖这些阶段。

Header/Footer 的 `style` 和 `processingStyle` 可以分别配置：

| style | 拖动和展示方式 |
| --- | --- |
| `fixed`（默认） | 指示器固定于边缘，不移动内容；外观动画由指示器实现 |
| `follow` | 内容随拉动位移，指示器跟随内容边缘进入 |
| `unFollow` | 跟随进入，到完全露出后固定在边缘 |

`processingStyle` 默认沿用 `style`；任务执行和结果停留期间均使用它。
拖动方式和执行方式不同时，内容从当前位置做弹簧过渡，不会在松手时跳到另一位置。
例如 `fixed → follow` 逐渐移到停留位置，`follow → fixed` 逐渐回到原位；
两个阶段都为 `fixed` 时，内容始终保持原位。任务结束后从当前位移连续回落。
指示器的位置和高度也按当前几何形态过渡，所有拖动/执行样式组合均适用，
自定义 builder 的 `visualOffset` 始终来自同一个视觉距离，不随样式切换跳变。
`IndicatorPosition.behind` 对实际揭开区域裁剪，即使 child 透明也不会透出未揭开的指示器。
布局层级不会随 style / processingStyle 切换；内容和指示器使用稳定的 key，保留列表和自定义组件状态。
回落到零时不会把指示器重新恢复为完整高度。
`fixed` 在边界外开始拉动时显示，任务和结果停留期间保持显示；
松手未触发、取消手势或结束钩子完成后直接隐藏，child 位置不变。
需要显示或隐藏动画时，由指示器子类实现；结束钩子的 Future 完成前仍保留指示器。
前景 `follow`/`unFollow` 连续移出边缘；后景布局回落至边缘后由 child 逐渐覆盖。
`always` 模式完成或取消后平滑回到边缘，保持常显。
`extent` 是指示器沿主轴的固定尺寸（纵向高度、横向宽度），也是非固定模式任务期间保留的拉动空间。
`unFollow` 沿主轴露出尺寸达到 extent 后停在边缘，内容仍继续随手势移动。
非固定模式会补偿命中滚动链的
原生 overscroll，避免额外位移和回弹叠加；不会替换 child 的 Physics。

### 阻尼和回落

与 EasyRefresh、SmartRefresher 的源码对照和差异见 [REFERENCE.md](REFERENCE.md)。
任务结束后，非固定指示器在回落期间保留结果状态，收回后恢复 idle；新手势清除旧结果。
默认进度图标在 drag/armed 间保持状态，执行或结果图标直接切换，尺寸保持不变。

上下拉使用相同的渐进阻尼：开始时视觉位移约为手指位移的一半，拉得越远，
新增的视觉位移越小。曲线按当前组件高度计算，分段拖动和一次拖动保持一致，
长距离拉动不再在两倍触发距离处突然停止。

`offset` 和 `progress` 仍按边界外的手指距离计算，默认触发阈值保持 80，可被两端配置和安全区修正。
`visualOffset` 表示组件自身阻尼及回落动画的位移，可供自定义指示器使用。
`releaseOffset` 是任务启动前的视觉距离快照，执行生命周期内保持不变，供开始动画使用。
原生 BouncingScrollPhysics 的回弹保留，只补足组件自身需要的位移，不叠加两次。

松手触发后，以弹簧动画过渡到 `extent`；未达阈值、取消和任务结束时回到零。
回落时再次按下保留当前位置，但新手势不会继承上次的触发进度。
系统设置 `MediaQuery.disableAnimations` 时跳过松手动画。
固定悬浮模式仍保持内容原位；`follow`、`unFollow` 展示阻尼位移。
普通组件、各类列表和 NestedScrollView 示例均使用 `follow`，可直接体验。

| visibility | 显示时机 |
| --- | --- |
| `onDrag`（默认） | 拖动、执行和结果停留期间显示；fixed 在开始拉动时直接显示 |
| `processing` | 仅任务执行和结果停留期间 |
| `always` | 常显；空闲时固定叠放在视口边缘 |
| `contentEmpty` | 内容无法滚动（为空或不足一屏）时按 `always` 常显；可滚动时按 `onDrag` 显示 |
| `hidden` | 隐藏指示器，仍正常触发回调 |

这些布局基于视口叠放，`always` / `contentEmpty` 不会在列表末尾插入 sliver 或增加滚动范围。
`contentEmpty` 通过布局后的子树滚动范围判断，内容长度或视口变化时自动重新探测；
隐藏页签中的滚动组件不参与判断，非滚动的静态 child 视为内容为空。
Header / Footer 的物理边缘由 scrollDirection、reverse 和 Directionality 决定；
仅 child 设置 reverse、PullRefresh 保持默认时，仍保持原有的顶部刷新、底部加载。

生命周期 Phase 包括 `idle`、`drag`、`armed`、`ready`、`processing`、`result`、
`ending`、`retracting`；结果 Result 包括 `none`、`success`、`failure`、`noMore`。
noMore 同时作为 Footer 持续的加载锁存在，不能用它替代生命周期阶段。
基类 `completeDuration` 默认为零；内置风格按各自默认时长展示结果，设为正值后先停留再结束、回落。
结果停留期间也保持任务锁。未捕获的异常显示 `failure`，并保留 Flutter 错误报告。
Footer 在 `hasMore: false` 或加载返回 `PullRefreshResult.noMore` 时显示 `noMore`
并禁用加载回调；配置了onLoad时仍接受到达滚动链底部后的上拉手势和阻尼回落。
显示遵循PullRefreshVisibility：onDrag随上拉和回落显示，always常显，contentEmpty在内容无法滚动时按always显示，hidden隐藏；
processing只在实际任务及其结果回落阶段显示，后续noMore手势不会触发任务或生命周期钩子。
布局继续遵循PullRefreshStyle，未配置onLoad时不展示Footer，也不接受该方向的拉动。
刷新任务成功清除内部noMore；外部hasMore仍由业务管理。

支持自定义外观、位置、Controller、独立触发、自动加载、二楼和物理配置；
不包含 sliver locator 或刷新加载并行。回调以 Future 完成或显式 finish 作为任务结束信号。

## NestedScrollView

```dart
PullRefresh(
  onRefresh: reload,
  onLoad: loadNextPage,
  child: NestedScrollView(
    floatHeaderSlivers: true,
    headerSliverBuilder: (context, innerBoxIsScrolled) => [
      SliverAppBar(
        pinned: true,
        floating: true,
        expandedHeight: 180,
        title: const Text('列表'),
      ),
    ],
    body: ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) => Text(items[index]),
    ),
  ),
)
```

保留 NestedScrollView 原有内外层 controller 协调关系。Tab 内的列表使用其
继承的 PrimaryScrollController；需要 overlap absorber/injector 的页面仍按
Flutter 的 NestedScrollView 方式配置。

## 任务期间锁定 child 滚动

`allowChildScrollWhileProcessing` 默认 `true`，刷新或加载任务占用期间（`ready` 到 `ending`，
包含开始/结束钩子、任务执行和结果停留）child 仍可正常滚动，保持原有行为。设为 `false` 时，
从下拉/上拉开始直到结果停留、结束钩子完成并回落至 `idle` 前，会吸收 child 触碰拖动和滚轮信号，
列表等可滚动组件不会移动，点击仍会传给 child；任务取消或完成后恢复滚动，不会残留锁定。
无论该参数取值，一次下拉/上拉起效后到松手前 child 都不会滚动，回拉只取消本次拉动，
不会同时滚动内容。

```dart
PullRefresh(
  allowChildScrollWhileProcessing: false,
  onRefresh: reload,
  onLoad: loadNextPage,
  child: ListView.builder(itemCount: items.length, itemBuilder: buildItem),
)
```

## 行为与边界

- 按下时通过 hit test 确定当前命中链上与 scrollDirection 同轴的 Scrollable，不遍历 controller
  的所有 attached positions；隐藏 Tab 和旁边列表不会参与边界判断。
- 子滚动链先消耗拖动，只有超出整条链可滚动距离的部分才累计刷新加载距离。
  支持同一次手势从列表内部滑到边界后继续拉动，以及 reverse 列表。
- 默认超过 80 逻辑像素的边界外手指位移后松开执行，触摸识别距离不计入。
  未达阈值、反向收回、取消、多指和不同轴手势不执行任务。
- 保留 child 的 Physics 和手势识别器；默认固定模式叠放指示器，不整体平移 child。
  默认滚轮、触控板滚动信号、惯性和程序滚动不执行任务；显式启用自动加载后可在接近终点时加载。
- 提供“刷新”和“加载更多”的无障碍语义操作，以及任务状态的 live region。
- 可以包裹整个 NestedScrollView，也可以放在 NestedScrollView.body 中。
  内层放法会同时检查命中链上的祖先和子树滚动位置；仅在内容区域拖动触发，
  Header 区域的拖动只滚动外层。指示器按 overlap absorber 的实际高度避让
  固定 Header，列表和普通组件均适用。
- 原生 WebView/PlatformView 不提供 Flutter ScrollPosition，不在支持范围内。
  标准同向拖动区域优先交给子组件；自定义识别器或原始 Listener 交互区域使用
  PullRefreshIgnore，避免把其拖动当成刷新。

验证：在 `packages/pull_refresh_plus` 目录执行 `flutter test` 覆盖包内行为；
在 `example` 目录执行 `flutter test` 覆盖示例页面交互。
`configuration_test.dart` 覆盖配置优先级、子树隔离、动态更新、noMore 保留、活动快照及嵌套内容；
`result_diagnostic_test.dart` 覆盖同步/异步结果诊断、兼容行为、结束钩子及不泄露返回数据。

## 代码组织与架构

对外仍只需导入 `package:pull_refresh_plus/pull_refresh_plus.dart`，原有构造参数和自定义 builder 保持兼容。
入口文件仅导出公开 API，内部实现按职责拆分：

| 目录/文件（`lib/src/`） | 职责 |
| --- | --- |
| `core/` | 主组件、会话与运动/配置：`pull_refresh.dart`、`pull_refresh_state.dart`、`pull_refresh_drag_engine.dart`、`pull_session.dart`、`pull_presenter.dart`、`pull_motion.dart`、`configuration.dart`、`localizations.dart`、`refresh_physics.dart` |
| `indicator/` | 指示器协议与基础：`indicator.dart`、`indicator_types.dart`、`indicator_state.dart`、`indicator_notifier.dart`、`indicator_layout.dart`、`default_indicator.dart`、`header.dart`、`footer.dart` |
| `indicator/header/`、`indicator/footer/` | 十种内置外观的 Header/Footer 角色类 |
| `indicator/indicators/` | 十种内置外观的绘制、进度与动画实现 |
| `indicator/styles/` | `fixed`/`follow`/`unFollow` 布局与样式切换合成器 |
| `controller/` | 外部控制：`controller.dart`、`pull_controller_bridge.dart` |
| `gesture/` | 手势与命中：`pull_gesture.dart`、`pull_hit_path.dart`、`scroll_chain.dart`、`pull_haptic.dart` |
| `scroll/` | 滚动观察：`pull_auto_load.dart`、`pull_content_probe.dart`、`pull_overlap_watcher.dart`、`scroll_context.dart` |
| `secondary/` | 二楼：`secondary.dart`、`secondary_controller.dart` |
| `core/pull_refresh.dart` | 公开 `PullRefresh` Widget；通过 `part` 引入 `core/pull_refresh_state.dart` |
| `core/pull_refresh_state.dart` | 组合根：依赖装配、宿主适配、生命周期与布局编排 |
| `core/pull_refresh_drag_engine.dart` | 普通手势拖动、任务执行与回落引擎（宿主接口） |
| `core/pull_presenter.dart` | 指示器状态、运动样式与展示层派生（Presenter） |
| `controller/pull_controller_bridge.dart` | Controller 绑定与快照发布（Bridge） |

状态编排采用组合与接口适配：`PullRefreshDragEngine` 通过 `PullRefreshDragHost`
读取宿主状态并输出拖动/任务动作，`PullRefreshPresenter` 只派生展示数据，
`PullSecondaryController` 独立管理二楼，`PullRefreshControllerBridge` 解耦外部控制器，
`PullAutoLoadController`、`PullContentEmptyProbe` 和 `PullOverlapWatcher` 通过回调观察事件。

一次拖动按“指针识别 → 滚动链剩余距离 → 边界外累计距离 → 阻尼动画”处理。
松手达到阈值后进入开始钩子；未达到阈值或取消时回落。
开始钩子完成后调用业务任务，任务完成后展示结果，结束钩子完成后再回落。
刷新与加载共享一个任务锁，
结果停留期间也不允许另一个任务进入；异常报告和销毁后的异步检查保留。
公开 phase 由核心统一发布，result 与 noMore 独立表达任务结果和持续加载锁，
场景适配层直接消费phase，不再从挂载时刻重新计时。

原先一个 State 同时负责手势、命中搜索、动画和布局，职责耦合过多。
现在手势只输出配置轴向的增量，滚动链只提供边界信息，动画只管理位移，
布局只消费已解析的展示状态；业务任务与生命周期统一由 indicator_notifier 调度，
刷新和加载共享一个任务锁。
每个样式独立定义几何形态、显示规则和内容移动；IndicatorPosition 独立控制布局层级。
三种运动样式共用 IndicatorViewport，由合成器统一构建，样式类只保留各自的计算规则。
后景布局在公共合成器中限制边缘位置并裁剪揭开区域，follow 组合完全露出后随内容移动。
指示器距离和内容位移保留两个独立动画；额外的展示过渡动画只混合具体布局的结果，
确保样式切换或过渡被新手势打断时不重置几何形态。

一次展示计算和一次 Controller 发布分别复用同一配置快照；空闲时读取最新配置，
活动操作仍使用自己的 Session，不跨帧缓存空闲配置。同步生命周期通知和帧后状态发布保留各自时机。
自动加载复用已经检查的滚动链和边界记录；手动加载仍重新获取观察到的滚动位置，
两者共用任务锁与 noMore，避免同一边界重复加载。

已调整两处行为耦合：`visibility` 只决定指示器是否显示，内容移动由 style
和动画位移决定；`hidden`、`processing` 不再造成内容在松手或完成时跳变。
若希望内容保持原位，应使用 `style: fixed` 及 `processingStyle: fixed`。
达到阈值的松手直接进入执行动画，不再先启动取消动画后立刻覆盖它。
拖动期间移除回调或禁用加载，松手仍会取消并回落。

继续使用原始 Listener 和命中链，适合普通组件及 NestedScrollView，
无需替换 child 的滚动控制器。搜索只进入命中的渲染子树，跳过隐藏 Tab 和旁支。
它仍需在每次按下时检查相关 Element，复杂页面的耗时需要实际测量；
手势边界仍使用命中链；仅可选自动加载通过滚动通知获得当前滚动上下文，不建立全局滚动注册表。
原始指针监听无法知道任意自定义手势的业务含义，未知识别器通过PullRefreshIgnore明确排除。

## 交互示例

在 `example` 目录运行 `flutter run`，首页列出十四个入口，点击进入各自的测试页面，
通过返回按钮回到入口列表：

- **普通组件**：不可滑动的 Column，下拉刷新、上拉加载；加载三次后禁用加载，
  回调返回success/noMore，下拉成功刷新重置数据并恢复加载，无需设置hasMore。
- **NestedScrollView**：带浮动折叠 Header、overlap absorber/injector 和内层 Tab。
  长列表初始 20 条，每次加载增加 10 条，40 条后没有更多数据；空内容 Tab 展示
  嵌套普通组件的刷新加载。两者共享数据，下拉刷新重置为 20 条。
  Header/Footer 可独立切换默认指示器及十种内置外观，沿用各风格默认运动。
- **ListView / GridView / SingleChildScrollView**：三个独立路由页面，分别展示线性列表、
  双列网格和可滚动 Column。初始 20 条，每次加载增加 10 条，40 条后禁用加载；
  下拉刷新重置为 20 条。列表内部拖动正常滚动，到达边界后继续拖动触发任务。
- **Nested 内层刷新**：PullRefresh 放在 NestedScrollView.body 中，包裹内层
  TabBarView。长列表和空内容都可刷新加载，并等待祖先 Header 达到对应边界，
  同样支持 Header/Footer 独立切换。
- **自定义指示器**：独立切换 Header/Footer 的自定义缩放及十种内置外观、拖动模式、执行模式和 Footer 显示时机，
  默认执行时“沿用当前样式”，例如选择 fixed 后内容在整个任务期间保持原位；
  也可以显式指定 processingStyle，分别测试拖动和执行阶段的不同样式。
  自定义缩放保留开始和结束动画（各 180 毫秒），十种内置外观使用各自的动画，展示进度及结果；
  结果停留与结束动画按所选风格执行，加载三次后没有更多数据。
  “设置 noMore”立即进入无更多数据状态，可结合四种Footer显示方式测试上拉展示；
  “重置 noMore”清零加载次数并恢复加载，下拉成功刷新也可恢复，内容区显示当前加载状态。
- **横向刷新加载**：独立页面切换普通组件、ListView、GridView、SingleChildScrollView 和
  NestedScrollView；可切换三种运动方式及前景/后景布局、Classic / Material / Cupertino / Bezier 外观、reverse 和 RTL。
  初始 12 条数据，每次加载增加 8 条，加载三次后停止；刷新重置数据和加载状态。
  页面关闭系统越界装饰，避免与自定义刷新展示叠加。
- **Controller 控制**：普通不可滑动组件，通过按钮程序化刷新、加载和重置 noMore，
  实时监听两端的 phase、result；加载三次后进入 noMore，刷新或重置后恢复加载。
- **独立触发配置**：分别切换 Header/Footer 的触发阈值、任意位置或仅边界起点、达到即触发。
  使用 ListView 和顶部、中部、底部定位按钮，比较连续拖到边界及松手前触发的行为。
- **自动加载**：切换自动加载开关和距底部触发距离，通过滚动或定位按钮触发加载。
  每次增加十条数据，加载三次后进入 noMore；支持重置，关闭自动加载后仍可手动上拉。
- **震动反馈**：独立切换 Header/Footer 的震动样式（none、selectionClick、lightImpact、
  mediumImpact、heavyImpact、vibrate），默认 mediumImpact / lightImpact。
  普通不可滑动组件；下拉刷新和上拉加载达到阈值时按所选样式触发震动，加载三次后进入 noMore，
  刷新重置加载次数，程序化与自动任务不震动。
- **二楼**：普通不可滑动主页面，切换二楼触发阈值（120/160/200）、高度（视口/260/320/420）
  和关闭回缩阈值（50/70/90），并可关闭「普通刷新回调」测试无 `onRefresh` 时仍可下拉进入二楼。
  下拉超过二楼阈值松手进入二楼，普通阈值之间松手仍正常刷新；
  二楼顶部栏可向上拖动回缩关闭（回缩期间实时显示 closing），内部列表可独立滚动不关闭二楼，
  也可点击「返回」或通过「打开二楼 / 关闭二楼」按钮程序化控制；打开时系统/AppBar 返回先关闭二楼。
- **参数测试**：集中调整 `PullRefresh` 的各项参数，包括 child 类型（ListView / GridView /
  SingleChildScrollView / 静态组件）、纵横方向、reverse、容器 `triggerDistance`、`autoLoadDistance`、
  `PullRefreshPhysics`（dragFactor、maxOverOffset、header/footer 上限和弹簧）、`initialRefresh`、
  `hasMore`、`onRefresh` / `onLoad` 开关、Header/Footer 样式、执行时样式、层级、显示策略、extent、
  结果停留和 safeArea、`labelBuilder` 模式、语义标签、子树 `PullRefreshConfiguration` 继承，以及
  `allowChildScrollWhileProcessing` 开关，便于直接验证任务期间 child 滚动锁定与各项配置行为。

普通组件和各类滚动组件不再放在同一个 TabBarView 中。
仅 NestedScrollView 页面保留内层“长列表 / 空内容”Tab，用于测试嵌套滚动切换。
退出示例后再次进入会重置该页面的数据和滚动位置。

回调模拟 600 毫秒延迟，用于观察指示器。入口代码在 `example/lib/refresh_demo_page.dart`，
页面实现按普通组件、嵌套滚动、普通滚动和自定义指示器拆分到 `example/lib/refresh_demo/`。
三种普通滚动页面共用刷新加载逻辑，通过组件类型选择 ListView、GridView 或 SingleChildScrollView。
页面交互测试在 `example` 目录执行：`flutter test test/widget_test.dart test/horizontal_demo_test.dart test/refresh_features_demo_test.dart test/haptic_demo_test.dart test/secondary_demo_test.dart test/nested_refresh_page_test.dart`。

