<img src="docs/assets/keyonce.png" width="84" alt="轻键">

# 轻键 KeyOnce · 重复输入修复

缓解 Codex 和 ChatGPT Work 控制 Mac 时，实体键盘单次按键产生两次输入的问题。支持同时接入多个受控应用，保留原有桌面控制连接。

**[下载 macOS 通用版](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/download/v1.1.0/KeyOnce-1.1.0-universal.zip)** · [发布说明与校验值](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/tag/v1.1.0) · [English](README.en.md)

macOS 13 及以上 · Apple 芯片与 Intel · [MIT 许可证](LICENSE)

<img src="docs/assets/settings-zh.png" width="470" alt="轻键设置，包含自动保护、单条注册、登录时打开和菜单栏选项">

## 安装

1. 退出旧版 Keyboard Guard。解压下载文件，将 `KeyOnce.app` 拖入「应用程序」并打开。
2. 保持「自动保护」开启。出现权限提示时，仅允许轻键访问受影响的应用，然后点「重试」。请勿授予整机控制权限。
3. 如需在后台持续运行，开启「登录时打开」。可关闭「在菜单栏中显示」，重新打开轻键即可返回设置。

此版本采用本地临时签名，未经 Apple 公证。macOS 可能阻止首次打开。请核对来源和校验值，参阅 [Apple 安全说明](https://support.apple.com/zh-cn/102445)，或从源码构建。

## 适用范围

默认接入具有多条键盘事件注册的受控应用。仅在单条注册时也出现重复输入的情况下，才需要扩大保护范围。关闭设置窗口后继续运行，暂停或退出后移除连接。

轻键不读取键码、不保存输入、不联网。应用权限和系统版本可能影响效果。飞书已完成原型实测，其他应用尚未逐一验证。[技术说明](docs/guard.md) · [故障分析](docs/investigation.md)

## 从源码构建

安装 Apple 命令行开发工具后，在仓库目录中执行以下命令。

```sh
./keyboard test
./keyboard guard
open "build/release/KeyOnce.app"
```

独立开源项目，与 OpenAI 和 Apple 无隶属关系。
