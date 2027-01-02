# 骰境 TRPG Android 3.0.15（188）

在 DiceRealm 目录执行命令。使用 Flutter 与 Dart 3.13.7 或符合 pubspec.yaml 的相容 SDK、JDK 17、Android SDK 36。建议在不含中文和空格的路径编译。此应用使用 Flutter 原生 Android 工程，最低 API 24。无需下载真实角色卡、私钥或配置公网地址即可调试。

```powershell
flutter pub get
flutter test --no-pub --concurrency=4
flutter build apk --debug --no-pub
```

## 角色和备团包

- 在设置里填入统一分享地址，示例为 `https://share.example.com/cardshare`。分享和跑团房间相互独立。房间地址保留原有 /room 路径，不要改成分享地址。
- 首页右上角菜单可以导入角色 JSON、粘贴完整角色链接或进入「备团包与口令」。角色链接支持雾灯与骰境的 CoC 7 和 D&D 5E。确认卡片将保存为新副本。详情页可导出单卡 JSON 或创建分享，首页可导出全部角色。旧展示链接需要从角色库重新分享。
- 「备团包与口令」支持导入雾灯生成的新版 JSON、ZIP 与链接。玩家粘贴口令逐条阅读，进度保存在本机。主持人输入雾灯另行提供的恢复码后，可复制条目口令、按原格式导出加密原包、生成分享链接或撤销。编辑剧本和重新选择导出格式请在雾灯完成。
- CoC 7 本机主持房间继续支持从备团包提取 NPC、怪物和图片到私有候选区，须先输入恢复码。D&D 备团包可从首页读写、分享和解锁。这里没有新增 D&D 房间战斗对象的自动部署。
- 协议见 FORMAT.md。_gh_backup 和 _p20_progress 是离线回归测试所需的基线节选，不包含仓库历史。部分旧格式样本只用于回归测试。打包时已排除签名材料、缓存、本机地址和构建产物。

## 构建签名版

发布时准备自己的 android/key.properties。storeFile 按 android/app 的相对路径配置。覆盖已有安装需使用原签名。示例中没有真实密码。

```properties
storeFile=upload-keystore.jks
keyAlias=your-alias
storePassword=replace-me
keyPassword=replace-me
```

```powershell
flutter build apk --release --dart-define=CARDSHARE_URL=https://share.example.com/cardshare
```

不预置地址时省略 dart-define，用户可手工填写。产物路径为 build/app/outputs/flutter-apk/app-release.apk。GitHub 更新所有者已替换为 example-org，使用自己的仓库时调整 lib/net/app_update_client.dart 和相应测试。公网房间旧地址已用文档示例值替换。
