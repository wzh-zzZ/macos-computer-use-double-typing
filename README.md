<img src="docs/assets/hero-zh.png" alt="轻键 KeyOnce · macOS 重复输入修复" width="100%">

**按一次 `7`，却出现 `77`？** 用 Codex 或 ChatGPT Work 控制 Mac 时，实体键盘有时会重复输入，连退格也会多删一个字符。轻键（KeyOnce）在后台缓解这个问题，无需重启桌面控制服务。

**[下载轻键 1.1.0 · 通用版 ZIP](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/download/v1.1.0/KeyOnce-1.1.0-universal.zip)**　·　[发布说明与 SHA-256](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/tag/v1.1.0)　·　[English](README.en.md)

macOS 13 及以上 · Apple 芯片与 Intel · 约 583 KiB · [MIT 开源](LICENSE)

## 同一组按键，三次对照

在飞书全局搜索框中，每轮先清空，再依次轻按 <kbd>7</kbd> <kbd>8</kbd> <kbd>9</kbd> <kbd>←</kbd> <kbd>退格</kbd>。光标左移一位后应只删除中间的 `8`。

| 开启保护 | 暂停保护 | 恢复保护 |
| :---: | :---: | :---: |
| `79` | `7799` | `79` |

这是飞书原型在一台 Mac 上的实体键盘实测。飞书和控制服务全程保持运行。当前版本支持多个应用，效果受应用、权限及系统版本影响。[查看实测与限制](docs/guard.md) · [故障分析](docs/investigation.md)

## 安装与使用

1. 解压下载文件，将 `KeyOnce.app` 拖入「应用程序」并打开。升级前请退出旧版 Keyboard Guard。
2. 保持「自动保护」开启。轻键会自动接入具有多条键盘事件注册的受控应用。若显示「无法接入」，请查看「权限说明」，仅授权受影响的应用后点「重试」。
3. 关闭设置窗口后，轻键继续运行。可选「登录时打开」，也可隐藏菜单栏图标。重新打开轻键即可返回设置。

> 当前版本采用临时签名，未经 Apple 公证。macOS 可能阻止首次打开。请核对来源及校验值，参阅 [Apple 安全说明](https://support.apple.com/zh-cn/102445)，或从源码构建。请勿授予整机控制权限。

<img src="docs/assets/settings-zh.png" width="470" alt="轻键设置，可调整自动保护范围、登录启动和菜单栏显示">

## 隐私与兼容性

轻键只检查事件注册和进程信息。[事件回调](src/GuardPolicy.h)原样返回事件，不读取键码、不保存输入、不联网。暂停或退出即可断开保护。

只有一条注册时也出现重复输入？可在设置中开启「包括只有一条键盘注册的应用」。如果未使用电脑控制时也出现重复输入，轻键可能不适用。

## 从源码构建

安装 Apple 命令行开发工具后，在仓库目录中执行以下命令。

```sh
./keyboard test
./keyboard guard
open "build/release/KeyOnce.app"
```

[反馈兼容性](https://github.com/wzh-zzZ/macos-computer-use-double-typing/issues/new)时，请注明系统和应用版本、开启与暂停保护时的按键结果。请勿附带私人消息、完整日志或敏感输入。

[中文分享海报](docs/assets/share-zh.png) · [English poster](docs/assets/share-en.png) · 独立开源项目，与 OpenAI 和 Apple 无隶属关系。
