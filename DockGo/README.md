# DockGo（停靠走起）

LiveContainer 多任务换皮插件（UIAddOn，宿主进程）。版本 1.1.2（修 ＋ 启动父 VC 崩溃：overlay 永不成为 key window，启动前恢复宿主 key window）
（按 LCSwitcher 路子重写：Passthrough overlay、通知+hook 维护
Decorated VC 注册表不用轮询、宿主 API 启动/切换、把手比例+吸附边
长按 0.5 秒拖、hook 校验降级、重复加载自停）。

开官方多任务，隐藏官方顶栏三钮与右侧快捷栏，换成自己的：
侧边小把手吸附可拖，点击展开玻璃栏列已运行应用、点按切换，
5 秒无操作自动收回；展开栏齿轮出设置；＋ 号仅运行应用界面
显示，点 ＋ 选应用运行另一个；主页键点按回 LC 桌面、长按
退出所有应用。双击暂不做（以后后台卡片）。

## 安装

把 `DockGo.dylib` 放进 LC 的 `Documents/Tweaks/UIAddOns/`
（模块页导入自动签名），插件管理里启用，杀 LC 重开。
多任务需在 LC 设置里开启，建议启动即最大化。

日志：`Documents/DockGo/dockgo.log`。
官方栏隐藏 fail-open：宿主接口变化时自动降级，不崩宿主。
