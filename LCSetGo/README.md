# LCSetGo（LiveContainer 设置插件）

LC UIAddOn 插件。1.0.10 范围：LC App 界面右上角齿轮胶囊，
与 App 大标题同步移动，被搜索栏顶走、回顶落回；点击打开面板，含版本信息、更新信息与在线更新。
设置项后续版本一步一步加。

- 版本：1.0.10（2026-12-29）
- 产物：`LCSetGo.dylib`（arm64，iOS 16+）
- 数据/日志：LC 容器 `Documents/LCSetGo/addon.log`
- 更新通道：GitHub API contents（`LCSetGo/version.json` + `LCSetGo.dylib`），raw 直链兜底

## 安装

1. LC 模块页进 `UIAddOns` 文件夹，导入 `LCSetGo.dylib`（导入自动签名；
   同名旧文件先删再导入）。
2. LC 设置 → 插件管理：确认「启用插件」开着。
3. 杀掉 LiveContainer 重开，App 界面右上角出现齿轮胶囊。

闪退逃生：系统设置关 Enable Add-Ons，或文件 App 删
`Tweaks/UIAddOns/LCSetGo.dylib`。

## 构建

`./build.sh`（Linux + Swift + Darwin SDK，同 SourceBox AddOn 路线）。
