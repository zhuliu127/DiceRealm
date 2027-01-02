# 骰境 TRPG Android 3.0.16（189）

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
- CoC 7 房间的 KP 仍可将 NPC、怪物和图片导入私有候选区。

## D&D 房间和头像

1. 在「按流程车卡」选择 D&D 5E，第一步「冒险者头像」可从系统相册选图。双指或滑杆缩放，拖动取景，点击确定。已有卡片可在详情页点铅笔编辑基本资料。确认保存后再绑卡。
2. 绑定角色时会发送头像缩略图，原图和设备文件路径留在本机。本人及 DM 可在审卡时看到缩略图，其他席位在审卡通过后可以看到。未选图片时使用首字占位。旧房间要更新已绑定的卡片时，在集结阶段重新提交。开团后可请 DM 暂停并解除绑定后再提交。
3. DM 在 D&D 5E 房间顶部点「备团 → 导入」。输入雾灯导出时的主持人恢复码，选择本机 JSON、ZIP、首页已保存的加密包，或粘贴完整的 CardShare 备团链接。链接中的密钥和主持人恢复码分别用于下载解密、打开主持人资料。请勿向玩家发送恢复码。
4. 预览并确认后，资料保存在主持档。相同版本同编号的模板重复导入会跳过，先导入 JSON 再导入 ZIP 可以补充图片。以雾灯导出时已有的 NPC、怪物、战斗和图片关联为准。纯文本中未标注的关系需由 DM 补选。包里记录的玩家不会取代房间玩家。
5. 点「遭遇 → 部署遭遇」可核对参战者。集结时可先加入候场，开始探索后可勾选已准备的角色与候场单位，直接发起先攻。正在战斗时可追加增援。默认隐藏新单位，可分别调整数量、隐藏状态、死亡豁免、AC、HP、先攻和速度。核对数值只改变本次副本。候场和参战的 NPC 与怪物合计上限 30 个。未能识别的攻击、复杂特性、状态免疫和法术保留为文字提示，由 DM 裁定。
6. 点「图片」或遭遇下的「关联图片」可先放大查看、添加遮罩和标记，点击「发布」才会替换全桌地图。图片名不会自动用作公开地图标题。建议使用带图片的 ZIP 或含图片的分享包。请将主持档视为私有资料。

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
