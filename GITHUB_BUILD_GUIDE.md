# 只用 GitHub 网页生成 RootHide DEB

你不需要安装 Xcode、Theos 或其他运行环境。仓库内的 `.github/workflows/build-deb.yml` 会让 GitHub 提供一台临时 macOS 构建机，完成编译、打包和架构校验。

## 一、创建仓库并上传

1. 下载并解压 `UIInspectorRootHide-source.zip`。
2. 登录 <https://github.com/new>。
3. Repository name 填写 `UIInspectorRootHide`。
4. 建议选择 **Public**；工程不包含账号、密钥或手机数据。Private 也能用，但会消耗账号包含的 macOS Actions 分钟数。
5. 点击 **Create repository**。
6. 在新仓库点击 **Add file → Upload files**。
7. 打开解压后的 `UIInspectorRootHide` 文件夹，上传“文件夹里面的内容”，不要把外层文件夹作为仓库中的二级目录。
8. 确认仓库首页能直接看到 `Makefile`、`Tweak.xm`、`control` 和 `UIInspectorRootHide.plist`，然后提交。

正确结构如下：

```text
仓库根目录/
├── .github/
│   └── workflows/
│       └── build-deb.yml
├── Makefile
├── Tweak.xm
├── control
├── UIInspectorRootHide.plist
├── README.md
└── GITHUB_BUILD_GUIDE.md
```

### 如果网页没有上传 `.github` 文件夹

1. 在仓库点击 **Add file → Create new file**。
2. 文件名完整输入：`.github/workflows/build-deb.yml`
3. 把本工程同名文件中的全部内容粘贴进去。
4. 点击 **Commit changes**。

工作流文件必须位于仓库根目录下的 `.github/workflows/`，否则 GitHub 不会识别。

## 二、启动构建

上传完成后，推送到 `main` 会自动触发第一次构建。也可以手动运行：

1. 打开仓库顶部的 **Actions**。
2. 如果出现确认页，点击 **I understand my workflows, go ahead and enable them**。
3. 左侧选择 **Build RootHide DEB**。
4. 点击右侧 **Run workflow**。
5. Branch 选择 `main`，再次点击绿色 **Run workflow**。
6. 等待任务出现绿色对勾，通常需要几分钟。

不需要添加 Secrets、证书或 Apple 开发者账号。

## 三、下载 DEB

1. 在 Actions 中打开刚才完成的构建记录。
2. 滚动到页面下方的 **Artifacts**。
3. 点击名称以 `.deb` 结尾的附件直接下载。

工作流会在上传前自动确认：

- Debian 包架构为 `iphoneos-arm64e`，适用于 RootHide。
- `UIInspectorRootHide.dylib` 确实存在于包中。
- 动态库同时包含 `arm64` 与 `arm64e`。

附件默认保留 30 天；下载后可以自行保存。

## 四、安装到手机

1. 把下载的 `.deb` 保存到 iPhone。
2. 使用 Sileo 或 Filza 打开并安装。
3. 执行一次 Userspace Reboot 或重启 SpringBoard。
4. 在 RootHide 管理器中为想检查的 App 开启 tweak 注入。
5. 完全退出目标 App 后重新打开。

插件默认进入所有 UIKit App。轻触 UI 会显示类名；三指轻点可以暂停或恢复。

## 常见问题

### Actions 中看不到工作流

检查 `.github/workflows/build-deb.yml` 是否位于仓库根目录，并且已经提交到默认 `main` 分支。

### 提示 `No targets specified and no makefile found`

说明工程被上传到了二级文件夹。把 `Makefile`、`Tweak.xm` 等文件移动到仓库根目录。

### 构建出现红色叉号

点开失败记录，再点红色步骤查看日志。保留完整错误日志，便于继续定位；不要只截最后一行。

### 下载的是 ZIP 而不是 DEB

本工程使用新版官方 `actions/upload-artifact@v7` 的直接文件上传模式，正常应下载 `.deb`。若 GitHub 客户端仍自动打包，解压一次即可得到 `.deb`，不要解压 `.deb` 本身。
