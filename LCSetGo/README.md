# LCSetGo（LiveContainer 设置插件）

LC UIAddOn 插件。App 界面右上角齿轮胶囊，点击打开设置面板，
含版本信息与在线更新。

- 版本：1.28.43（2027-01-01）
- 产物：`LCSetGo.dylib`（arm64，iOS 16+）
- 数据/日志：`Documents/LCSetGo/addon.log`，StikJIT 日志
  `Documents/LCStikJIT/addon.log`
- 更新通道：GitHub API contents（`LCSetGo/version.json` + `LCSetGo.dylib`），raw 直链兜底

## 功能

- 窗口：隐藏窗口栏 / 隐藏快捷栏 / 多任务控制按钮 /
  单任务控制按钮（开=安装 global 副本，关=卸载）/ 多任务模式 /
  new快捷栏（ZC 式竖栏）/ App切换器（原生 scroll 后台卡片，
  横滑/上滑关/点空白回桌面，切换器内隐藏悬浮按钮）
- 桌面：多任务角标 / 软件版本 / 自动图标颜色（默认开，
  跟随系统深浅）/ 屏幕悬浮按钮（默认关，点击回桌面，
  长按退出所有应用）
- 系统：修复文件导入 / 模块自动签名（空密码证书、导入竞态
  二次扫描等修复）/ 默认覆盖安装（默认开）/ 应用保活
  （默认关，静音音频）/ StikJIT
- StikJIT（多任务模式）：面板开关默认关；开自动把 LC 的
  JIT 工具切到 StikDebug，关还原原选择；「导入配对文件」
  自动复制改名为 `Documents/LCStikJIT/pairingFile.plist`，
  按钮旁红「未导入」/绿「已导入」状态。引擎不内嵌
  （插件瘦身），首次开启自动下载载荷（多路线兜底，ZCJIT 1.0.2 /
  StikJIT 2.0.1，sha256 校验），面板显示载荷状态
  （未下载/下载中/已就绪/失败重试）。需 iOS 17.4+、开发者模式、
  LocalDevVPN 回环与配对文件。经典（单任务）模式暂不支持。
  多客体占用自动释放，日志封顶自动清理。
- 壁纸：自定义壁纸，深色模式调暗 25%；壁纸模式 App 名称、
  版本号、「共N个 App」计数白字加强阴影；面板磨砂通底更透，
  自绘壁纸背景透图
- global 自愈同步：global 副本已存在且与 UIAddOns 不一致时，
  宿主启动自动用 UIAddOns 覆盖同步 global。闪退救援只覆盖
  UIAddOns 一份，重启后 global 自己跟上

## 安装

1. LC 模块页进 `UIAddOns` 文件夹，导入 `LCSetGo.dylib`（导入自动签名；
   同名旧文件先删再导入）。
2. LC 设置 → 插件管理：确认「启用插件」开着。
3. 杀掉 LiveContainer 重开，App 界面右上角出现齿轮胶囊。

闪退逃生：系统设置关 Enable Add-Ons，或文件 App 删
`Tweaks/UIAddOns/LCSetGo.dylib`。

## 构建

`./build.sh`（Linux + Swift + Darwin SDK）。本地构建须用
`build-support/` 的 os_version_check.c 与 custom tbd，
禁止 dynamic_lookup，产物与上一稳定版对齐依赖与符号绑定，
真机装测通过才可发布。
