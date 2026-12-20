# ZCJIT 在线更新通道

ZC 内置 JIT 载荷 `ZCJIT.framework` 的在线更新通道。宿主读取 `version.json` 判断是否有新版，下载后校验再替换本地载荷。

## 文件

- `version.json`：更新清单
- `ZCJIT.framework.zip`：载荷包

## version.json 字段

- `version`：载荷版本，与载荷内 `ZCJIT.framework.module.json` 的 `version` 一致
- `engine`：引擎标识，如 `StikJIT 2.0.1`
- `sha256`：`ZCJIT.framework.zip` 的 SHA-256（小写十六进制）
- `size`：`ZCJIT.framework.zip` 的字节数
- `date`：发布时间，`YYYY-MM-DD HH:mm`（CST）
- `url`：载荷包的下载地址

## zip 结构

zip 根目录含两项：

- `ZCJIT.framework/`：整个 framework 目录，含 `ZCJIT` 二进制与 `Frameworks/StikJIT.framework/StikJIT`
- `ZCJIT.framework.module.json`：模块描述文件

打包保留符号链接与可执行位（`zip -ry`）。

## 发新版

1. 更新载荷，并同步 bump `ZCJIT.framework.module.json` 的 `version`。
2. 重新打包 `ZCJIT.framework.zip`。
3. 同步更新 `version.json` 的 `version`、`engine`、`sha256`、`size`、`date`，其中 `version` 必须与 `ZCJIT.framework.module.json` 的 `version` 相同。
4. `version.json` 与 `ZCJIT.framework.zip` 同批推送，避免清单与载荷不一致。
