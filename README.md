# UI Inspector (RootHide)

适用于 **iPhone 15 Pro Max / iOS 17.1.1 / Dopamine RootHide** 的轻量 UIKit 检查插件。

## 功能

- 默认开启，轻触任意 UIKit 界面元素后显示真实运行时类名。
- 青色边框高亮被点中的 View。
- 同时显示公开 UIKit 类型、Accessibility 标识/名称、文本、所属控制器、位置和父视图链。
- 不吞掉原 App 的点击，原按钮仍会正常响应。
- 三指轻点可暂停或恢复检查。
- 自动隐藏安全输入框的内容。
- 通过 `com.apple.UIKit` 过滤器注入 UIKit App，也可检查系统界面和 SpringBoard。

> SwiftUI 的命中结果通常会显示其底层 UIKit/SwiftUI Hosting View；若控件提供了 Accessibility 信息，浮层也会一并显示语义名称。

## 构建

### 方式一：只用 GitHub 网页（推荐）

工程已包含 GitHub Actions 自动构建文件，不需要自己安装运行环境。按照 [`GITHUB_BUILD_GUIDE.md`](GITHUB_BUILD_GUIDE.md) 上传到 GitHub 后，在 Actions 页面运行 **Build RootHide DEB**，构建成功即可直接下载 `.deb`。

工作流使用 GitHub 的 macOS 构建机、RootHide 官方 Theos 和 `roothide` package scheme，并会验证最终包为 `iphoneos-arm64e`，动态库同时包含 `arm64` 与 `arm64e`。

### 方式二：本地 RootHide Theos

需要使用 RootHide 版 Theos。若尚未安装，请按 RootHide 官方开发文档安装：

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/roothide/theos/master/bin/install-theos)"
```

进入本工程目录后执行：

```sh
make clean package
```

`Makefile` 已设置 `THEOS_PACKAGE_SCHEME = roothide`，生成的 `.deb` 位于 `packages/`。

## 安装

可以在电脑上通过 Theos 安装：

```sh
make package install THEOS_DEVICE_IP=你的手机IP
```

也可以把 `packages/` 中最新的 `.deb` 传到手机，用 Sileo 或 Filza 安装，然后执行一次 Userspace Reboot / 重启 SpringBoard。已经在后台运行的 App 需要完全退出后重新打开。

在 RootHide 管理器中，应确保目标 App 已允许 tweak 注入；如果某个 App 被列入黑名单，本插件不会出现在该 App 内。

## 只注入指定 App（可选）

默认配置会进入所有 UIKit App。若只想检查某一个 App，把 `UIInspectorRootHide.plist` 改为目标 Bundle ID，例如：

```plist
{ Filter = { Bundles = ( "com.example.target" ); }; }
```

修改后重新构建、安装，并彻底退出目标 App 后再打开。

## 使用

1. 打开任意 App。
2. 正常轻触目标 UI。
3. 查看高亮框和信息浮层；浮层约 3.2 秒后自动消失。
4. 三指同时轻点一次可暂停，再次三指轻点恢复。

## 文件说明

- `Tweak.xm`：触摸识别、View 命中测试、高亮和信息浮层。
- `UIInspectorRootHide.plist`：注入范围。
- `Makefile`：arm64/arm64e 与 RootHide 打包配置。
- `control`：Debian 软件包信息。

## 兼容性与排错

- 本项目最低部署版本为 iOS 15，包含 `arm64` 与 `arm64e`；iPhone 15 Pro Max 使用其中的 `arm64e` 构建。
- 若安装后没有显示，请先确认 RootHide 已为目标 App 启用注入，再彻底退出并重开 App。
- 若只在部分 App 中失效，检查该 App 是否位于 RootHide 黑名单，或是否使用了独立的扩展/系统 UI 进程。
- 若担心全局注入影响稳定性，先按上面的方式把过滤器限制为单个 Bundle ID。

RootHide 官方说明：<https://github.com/RootHide/Developer>
