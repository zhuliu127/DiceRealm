// ============================================================
// main.dart — 应用入口
//
// 启动顺序：先把角色卡读进内存，再起 UI。
// 读盘失败不会阻塞启动（repo 会记下 lastError 并给空列表），
// 这样即使 JSON 被写坏，用户也能进首页而不是看到白屏。
// ============================================================

import 'dart:async' show unawaited;
import 'dart:io' show Directory, Platform;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'repo/ai_probe_io.dart';
import 'repo/character_repo.dart';
import 'repo/cloud_device_id.dart'
    show FileDeviceIdStorage, deviceIdStorage;
import 'repo/file_room_save_store.dart';
import 'repo/recent_room_credential.dart'
    show FileRecentCredentialStorage, recentCredentialStore;
import 'repo/settings_repo.dart';
import 'repo/share_store.dart';
import 'net/cloud_room_backup.dart'
    show finalizeOnLeave, installCloudBackupRuntime;
import 'net/share_client.dart';
import 'ui/room/room_boot.dart' show installRoomSaveStore;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = CharacterRepo();
  // 设置先读：房规数值上限是「每次生成现读」的，早读一步，
  // 第 0 步生成随机卡时就已经按玩家的上限在算。
  final settings = SettingsRepo(probe: HttpAiProbe());
  // 分享：地址是**现读**设置里的 shareBase（改完设置立刻生效，
  // 不需要重建客户端）；记录单独一个文件，方便把删除口令和角色卡分开清理。
  final shareStore = ShareStore();
  final share = ShareService(
    client: ShareClient(baseProvider: () => settings.shareBase),
    store: shareStore,
  );
  await Future.wait<void>(<Future<void>>[
    repo.load(),
    settings.load(),
    shareStore.load(),
  ]);
  // 房间存档：能拿到应用目录就落盘（切后台被系统回收也不丢），
  // 拿不到就保持内存实现 —— 存档不可用绝不能挡住启动。
  await _installRoomSaves();
  runApp(DiceRealmApp(repo: repo, settings: settings, share: share));
}

/// 把房间存档换到文件后端。
///
/// 目录用**应用文档目录**而不是缓存目录：缓存会被系统在空间紧张时清掉，
/// 存档放那里等于随机丢档。
Future<void> _installRoomSaves() async {
  // ★ 2.51.9 审计 P3-14：拆成独立小节 —— 原先单一大 try 里任何一步
  //   抛异常都会让后续组件（凭据/deviceId/云备份/生命周期）静默退化为内存实现。
  Directory? docs;
  try {
    docs = await getApplicationDocumentsDirectory();
  } catch (e) {
    debugPrint('[SAVE] documents dir FAILED: $e');
    return;
  }

  // 1) 房间存档文件后端
  try {
    final Directory dir = Directory(
      '${docs.path}${Platform.pathSeparator}room_saves',
    );
    final FileRoomSaveStore store = FileRoomSaveStore(dir);
    installRoomSaveStore(store);
    debugPrint('[SAVE] installed FileRoomSaveStore at ${dir.path}');
    store.loadSync();
  } catch (e) {
    debugPrint('[SAVE] room save store FAILED: $e');
  }

  // 2) 最近房间凭据 + deviceId（独立私有目录，不进存档快照）
  try {
    final Directory credDir = Directory(
      '${docs.path}${Platform.pathSeparator}.room_credentials',
    );
    recentCredentialStore = FileRecentCredentialStorage(credDir);
    deviceIdStorage = FileDeviceIdStorage(credDir);
  } catch (e) {
    debugPrint('[SAVE] credential store FAILED: $e');
  }

  // 3) 云端备份运行时
  try {
    installCloudBackupRuntime();
  } catch (e) {
    debugPrint('[SAVE] cloud backup runtime FAILED: $e');
  }

  // 4) 生命周期观察者（仅 detached 触发离房保活）
  try {
    WidgetsBinding.instance.addObserver(_P20LifecycleObserver());
  } catch (e) {
    debugPrint('[SAVE] lifecycle observer FAILED: $e');
  }
}

/// ★ P20：App 生命周期观察者。
///
/// **只**在 [AppLifecycleState.detached]（App 即将终止）触发
/// [finalizeOnLeave] —— 它内部只捕获纯数据上下文、全链路 try/catch、
/// best-effort fire-and-forget（先末次 `POST /backup` 再 `POST /suspend`）。
/// 短暂切后台 / 切前台 / 失焦**一律不动作**，避免给还在房里的玩家造成
/// `room_suspended`（主理人 D-5）。崩溃兜底靠服务端 30 天 TTL，不靠客户端。
class _P20LifecycleObserver extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.detached) return;
    try {
      unawaited(finalizeOnLeave());
    } catch (_) {
      // 保活是 best-effort：绝不让 App 退出路径抛异常。
    }
  }
}
