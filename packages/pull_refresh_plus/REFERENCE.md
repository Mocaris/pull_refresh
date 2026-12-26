# 指示器布局与动画对照

源码核对日期：2026-12-25。以下比较固定到具体提交，避免默认分支变化影响结论。

- EasyRefresh：默认分支 `v4`，提交 `dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862`。
- SmartRefresher：默认分支 `master`，提交 `0be096c1a822fb03b38115cd76d1bee7e5afdaa2`。

## 布局不能只按名字映射

SmartRefresher 的 Header 使用 `RefreshStyle`，Footer 使用 `LoadStyle`；后者主要控制
sliver 的布局占用，不是一套对称的 Header 动画。
EasyRefresh 的 `IndicatorPosition` 控制 `above/behind/locator/custom`，绘制层级与
具体指示器内部的位置、外观动画分开处理。
本项目使用 `IndicatorPosition` 表示布局层级，`PullRefreshStyle` 独立表示运动；
`PullRefreshStyle.behind` 已移除，后景布局统一由 `IndicatorPosition.behind` 控制。

| PullRefresh | 源码参照与保留的行为 |
| --- | --- |
| `fixed` | 参考 SmartRefresher `Front` 的前景展示；按本组件约定保持 child 原位，布局不添加透明度动画，显示与隐藏动画由指示器子类定义。不是直接复制 `Front`。 |
| `follow` | 对应 SmartRefresher `Follow` 的跟随含义；固定高度指示器与 child 边缘一起进入，回落时一起退出。 |
| `unFollow` | 对应 SmartRefresher `UnFollow` 的到边缘后停止含义；指示器完全露出后固定，child 继续移动。 |
| `IndicatorPosition.behind` + `follow` | 参考 EasyRefresh `behind` 的后景绘制；按本组件约定保持固定高度，先由 child 揭开，再跟随 child。SmartRefresher `Behind` 会按越界距离约束指示器尺寸，不能直接等同。 |

`PullRefreshVisibility.always` 表示视口边缘常显，不等于 SmartRefresher
`LoadStyle.ShowAlways` 的常驻布局占用；`processing` 也不会向列表插入新的 sliver。
保留现有 API 和滚动链处理，普通组件、列表、NestedScrollView 使用同一套展示规则。

## 当前布局的问题与本次修正

三种运动方式各自实现几何位置。设拉动视觉距离为 d、指示器高度为 h：
fixed 的边缘位置为 0；follow 为 d-h；unFollow 为 min(0,d-h)。
IndicatorPosition.behind 将位置限制为不小于 0，因此与 follow 组合时为 max(0,d-h)。
Footer 从底部计算同样的位置，不翻转文字或整个场景。

原来的 behind 只通过 Stack 顺序让 child 遮挡指示器，透明 child 会透出未揭开区域。
现在保持指示器高度不变，只裁剪实际露出的边缘区域；原生 overscroll 与 NestedScrollView
的重叠补偿继续参与计算。样式过渡仅混合运动几何，层级始终由 IndicatorPosition 控制，
后景始终按内容揭开的空间裁剪。
裁剪与几何过渡都不添加透明度动画。

这与 SmartRefresher Behind 按 overscroll 改变 child 高度不同：本项目固定高度以保持
场景、文字和自定义指示器的布局稳定。fixed 继续从开始拖动时显示，child 保持原位；
follow 与 child 一起移动；unFollow 完全露出后停住；behind 先揭开，再跟随。

## 结果呈现由风格决定

共享布局和场景阶段桥接不添加结果图标或文案。Classic、WaterDrop 本身采用文字状态，
可复用 TextIndicatorResult；Material、Cupertino、Bezier、BezierCircle 和三种场景
使用自身完成效果，不切换成统一的“刷新成功 / 加载成功”行。
状态快照、结果停留与 onEnd 不变，非文字风格保留 Semantics 状态说明。

## 动画核对与调整

各默认外观是否与原版一致、仍缺少的阶段和几何，见 [ANIMATION_AUDIT.md](ANIMATION_AUDIT.md)。
Material、Cupertino 的主要视觉帧有原生对照；Bezier、BezierCircle、WaterDrop、WaterDropMaterial 已移植原版绘制及完整视觉阶段，
并使用固定版本参考绘制做像素对照；Phoenix、Taurus、Delivery 的路径、布局、控制器与视觉阶段也已移植并通过原版像素对照。
Phoenix 默认1000ms结果停留，done停止太阳时钟；Taurus 默认250ms飞机退场，运动周期逐次变号；
Delivery 使用200ms合并、1600ms运动、16px漂浮，默认100ms结果停留后结束钩子等待500ms完成退场和云层渐隐。

十种内置外观分别适配为 `PullRefreshHeader` / `PullRefreshFooter` 子类，包含 Classic、Material、Cupertino、
Bezier、BezierCircle、WaterDrop、WaterDropMaterial、Phoenix、Taurus 和 Delivery。各子类按当前 phase、result 和 progress
控制旋转、进度揭开、波浪回弹、水滴收缩或圆球位移；公共布局不添加透明度动画。
Header/Footer 可独立选择外观，并继续组合三种运动方式及前景/后景布局。核心视觉行为适配当前任务生命周期，
不逐像素复制上游的 sliver 结构、额外物理参数或全部选项。
类与源码的对应关系及完整版权见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

SmartRefresher 在完成状态停留后释放浮动高度，并通过滚动物理回落；普通 Header
在越界距离归零时恢复 idle。EasyRefresh 将任务结束拆为 `processed` 和 `done`，
回落仍保留结果，再进入 inactive。PullRefresh 因此在 task Future 完成后保留
success/failure/noMore，直到回落结束；新手势清除旧结果，重新从 drag 开始。
`completeDuration` 控制结果停留和任务锁；新增 onStart/onEnd 支持业务自己的异步动画。
公共配置与生命周期位于 indicator.dart，角色基类分别位于 header.dart、footer.dart，
各风格在 header/、footer/ 中独立继承。共享外观使用 mixin 复用绘图，箭头、锚点和
运动方向由具体角色提供，外观实现不再读取 state.isHeader 判断角色；
物理边界与状态快照仍保留 isHeader，因为滚动链需要区分上下边界。
状态快照位于 indicator_state.dart，
独立 ChangeNotifier 在 indicator_notifier.dart 统一执行开始钩子、任务、结果停留和结束钩子。
主组件继续管理手势和滚动链，样式类继续负责几何形态与绘制层级。

当前架构将一次命中路径交给pull_hit_path.dart统一采集，手势归属和scroll_chain.dart共用它；
命中的同轴内层PullRefresh优先，同向标准拖动区域优先交给子组件，PullRefreshIgnore用于显式排除。
滚动范围只计入shouldAcceptUserOffset接受用户滚动的位置。
pull_session.dart固定一次操作的指示器、方向、阈值和回调，回落完成后释放；hasMore继续实时读取。
回调支持PullRefreshResult.success/failure，加载还支持noMore；旧void回调按成功处理。
indicator_notifier保存加载返回的noMore，成功刷新清除，失败刷新保留；外部hasMore=false始终禁用加载，
false→true可显式清除内部noMore，普通重建不清除。
参照EasyRefresh的noMoreLocked保留展示偏移并阻止任务执行：本项目onLoad存在时仍允许noMore手势，
显示由PullRefreshVisibility、几何由PullRefreshStyle决定，不引入其infiniteOffset或sliver常驻占位。
indicator_notifier.dart统一发布result/ending/retracting阶段，场景适配不再建立独立结果计时器。
scroll_chain.dart读取NestedScrollView的overlap，主组件在布局完成后合并变化通知；
indicator_layout.dart只接收边缘几何，不再查找NestedScrollView。

Material 外观进一步对照项目 Flutter SDK 的 `material/refresh_indicator.dart`。
原来的入场缩放和圆盘额外旋转已移除，使用原生 RefreshProgressIndicator 的弧线和箭头动画。
fixed 圆盘以 1.5 倍位置因子从边缘进入，弧线值为位置进度的 0.75 倍，
前景颜色在达到触发距离时完全显现；以现有 triggerDistance 替代原生按视口尺寸计算的阈值。
松手归位等待 150 毫秒后运行任务，取消沿边缘退回 200 毫秒，结果原位缩小 200 毫秒。
默认结果停留改为零；默认 extent 改为 89，匹配原生 40 像素停留偏移及含 margin 的 49 像素圆盘。
Material 自行要求在取消回落时保留构建；Cupertino、Delivery 也按各自回落动画要求保留构建。
跟随布局继续自行控制几何，公共布局不引入 Material 的颜色或缩放动画。
`material_indicator_test.dart` 直接同时构建原生与当前指示器，按相同归一化进度比较
拖动、归位、取消和结束帧的位置、尺寸、进度弧与前景颜色。

Cupertino 外观对照项目 Flutter SDK 的 `cupertino/refresh.dart`：半径 14、边缘偏移 16，
拖动刻度使用 `Interval(0, 0.35, curve: Curves.easeInOut)`，armed 即开始转动。
默认 follow，执行停留 extent 为60，绘制区随实际拉动空间变化，避免固定高度画布将刻度推到边缘之外。
结果停留为零；done 半径为14乘回落空间与触发距离的比值，
回落到触发距离的 10% 时隐藏。保持 PullRefresh 的松手触发规则、阻尼、嵌套滚动和三种运动方式及前景/后景布局，
不移植原生 sliver 的任务触发和占位机制，不添加 Material 的 150/200 毫秒动画等待。
取消时记录最后一次拖动的刻度进度与阻尼距离，按剩余距离同步减少刻度，避免松手帧跳变。
Cupertino 使用已有的回落保留标记；仅 processing 显示模式也据此保留完成后的回落展示。
`cupertino_indicator_test.dart` 直接对照原生 buildRefreshIndicator，检查刻度、透明度、
位置、半径和旋转状态；另外覆盖三种运动方式及前景/后景布局、横向、反向、取消、结果回落与关闭动画。

EasyRefresh 的 Cupertino 指示器按拉动进度揭开，并用 AnimatedSwitcher 处理状态切换；
经典指示器也把 drag/armed 作为同一图标阶段。PullRefresh 默认图标在 drag/armed 间
保留同一个进度组件，ready/processing 间也保留同一进度组件，进入结果时直接替换图标，不采用淡入淡出。
图标区域固定为 20×20，避免状态切换改变尺寸；包括 fixed 在内的所有布局都不添加
透明度动画，指示器子类自行定义外观动画，并通过 onStart/onEnd 等待动画完成。

拉动位移继续积分 Flutter 的 iOS friction 曲线，避免拖动事件分段方式影响阻尼。
松手和回落继续使用 Flutter BouncingScrollPhysics 的弹簧；不照搬 SmartRefresher
默认的 mass=2.2、stiffness=150、damping=16，以保留已约定的 Apple 风格。Bezier 和 BezierCircle 的波浪自身使用原版距离/速度弹簧，
指示器绘制尺寸随实际拉动空间变化；内容仍由现有滚动与布局系统管理。
系统关闭动画时跳过布局的时间过渡，空间进度仍随手势变化；自定义动画由指示器实现自行处理。

## 可复核的源码

- [SmartRefresher：RefreshStyle、LoadStyle](https://github.com/peng8350/flutter_pulltorefresh/blob/0be096c1a822fb03b38115cd76d1bee7e5afdaa2/lib/src/smart_refresher.dart#L83)
- [SmartRefresher：sliver 布局与位置补偿](https://github.com/peng8350/flutter_pulltorefresh/blob/0be096c1a822fb03b38115cd76d1bee7e5afdaa2/lib/src/internals/slivers.dart#L188)
- [SmartRefresher：完成状态与回落](https://github.com/peng8350/flutter_pulltorefresh/blob/0be096c1a822fb03b38115cd76d1bee7e5afdaa2/lib/src/internals/indicator_wrap.dart#L245)
- [EasyRefresh：IndicatorPosition](https://github.com/xuelongqy/flutter_easy_refresh/blob/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/indicator/indicator.dart#L93)
- [EasyRefresh：Stack 绘制层级](https://github.com/xuelongqy/flutter_easy_refresh/blob/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/easy_refresh.dart#L1235)
- [EasyRefresh：processed 到 done](https://github.com/xuelongqy/flutter_easy_refresh/blob/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/notifier/indicator_notifier.dart#L1181)
- [EasyRefresh：Cupertino 进度和状态过渡](https://github.com/xuelongqy/flutter_easy_refresh/blob/dcdbb8143e1277fc02eeef6a3ccb61a8fc0e2862/packages/easy_refresh/lib/src/styles/cupertino/cupertino_indicator.dart#L98)

## 当前项目的横向适配

PullRefresh 新增 scrollDirection 与 reverse，默认配置保持纵向行为。
手势读取主轴位移，滚动链只收集同轴 Scrollable，并依据每层 axisDirection 判断物理边界；
Header/Footer 的任务角色由组件配置的 AxisDirection 解析，因此支持 RTL 和 reverse。

样式的标量位置公式不变，IndicatorViewport 沿主轴定位；内容平移、behind 揭开区域、
原生 overscroll 补偿及 NestedScrollView overlap 避让均使用同一轴向。
不会通过旋转整个 child 来模拟横向，也不改变 child 的控制器和 Physics。
状态提供 axis、axisDirection、axisVector，风格类分别调整箭头、文字排版和绘图方向。

与上游不同，当前 BezierCircle 和 WaterDrop 也适配了横向；三种场景仍只支持纵向。
新增横向页面覆盖五种内容、三种运动方式及前景/后景布局、四种外观、reverse 和 RTL。
