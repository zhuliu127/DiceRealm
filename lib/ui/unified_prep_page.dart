import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../net/share_client.dart';
import '../repo/prep_pack_reader.dart';
import '../repo/prep_share_reader.dart';
import '../repo/repo_scope.dart';
import 'room/room_prep_source.dart';

/// Stores only original sealed files, not a plaintext copy of the host notes.
class UnifiedPrepPage extends StatefulWidget {
  const UnifiedPrepPage({super.key});
  @override
  State<UnifiedPrepPage> createState() => _PrepState();
}

class _PrepState extends State<UnifiedPrepPage> {
  final link = TextEditingController(),
      secret = TextEditingController(),
      code = TextEditingController();
  bool keeper = false, busy = false;
  String error = '';
  UnifiedPrep? pack;
  Map? host;
  final unlocked = <String, Map>{};
  final docs = <File>[];
  Map? shared;

  @override
  void initState() {
    super.initState();
    _run(_refresh);
  }

  @override
  void dispose() {
    link.dispose();
    secret.dispose();
    code.dispose();
    super.dispose();
  }

  Future<Directory> _dir() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/sealed-prep')
          .create(recursive: true);
  Future<void> _refresh() async {
    final dir = await _dir();
    final files = await dir
        .list()
        .where((f) => f is File && f.path.endsWith('.pack'))
        .cast<File>()
        .toList();
    docs
      ..clear()
      ..addAll(files);
  }

  Future<void> _run(Future<void> Function() fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await fn();
    } on FormatException catch (e) {
      error = e.source == null && e.message.length < 100
          ? e.message
          : '资料不完整，请检查备团包和口令';
    } on ShareException catch (e) {
      error = e.message;
    } catch (_) {
      error = '未能完成，请检查文件、网络与存储空间';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _copy(String s) async {
    await Clipboard.setData(ClipboardData(text: s));
    _notice('已复制，请妥善保管');
  }

  Future<bool> _confirm(String title, String message) async {
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('确认'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _open(Future<Uint8List?> source, {bool saved = false}) async {
    final k = secret.text.trim();
    final raw = await source;
    if (raw == null || !mounted) return;
    final p = await Isolate.run(() => UnifiedPrep.parse(raw));
    final h = keeper
        ? await Isolate.run(() async => (await p.restore(k)).host)
        : null;
    final dir = await _dir();
    final dest = File('${dir.path}/${p.id}.pack');
    if (!saved) {
      final replace = await dest.exists();
      if (!await _confirm(
        replace ? '更新同版备团包？' : '加入本机资料？',
        '${p.title} · ${p.system == "coc7" ? "CoC 7" : "D&D 5E"} · ${p.entries.length} 条\n只在本机保存加密原包。${replace ? '会替换已有文件，保留仍有效的条目口令。' : ''}',
      )) {
        return;
      }
      final tmp = await File('${dest.path}.tmp').writeAsBytes(raw, flush: true);
      await tmp.rename(dest.path);
      await File('${dest.path}.name').writeAsString(p.title, flush: true);
      await _refresh();
    }
    final progress = File('${dest.path}.codes');
    unlocked.clear();
    if (!keeper && await progress.exists()) {
      for (final c in await progress.readAsLines()) {
        try {
          unlocked[c] = await p.unlock(c);
        } on FormatException {
          continue;
        }
      }
    }
    final record = File('${dest.path}.share');
    shared = keeper && await record.exists()
        ? jsonDecode(await record.readAsString())
        : null;
    if (!mounted) return;
    pack = p;
    host = h;
    secret.clear();
    link.clear();
    code.clear();
  }

  Future<void> _unlock() async {
    final c = code.text.replaceAll(RegExp(r'\s+'), '').replaceAll('＃', '#');
    final row = await pack!.unlock(c);
    unlocked[c] = row;
    final file = File('${(await _dir()).path}/${pack!.id}.pack.codes');
    await file.writeAsString(unlocked.keys.join('\n'), flush: true);
    if (mounted) code.clear();
  }

  Future<void> _export() async {
    final p = pack!;
    final name = p.title.replaceAll(
      RegExp(r'[^a-zA-Z0-9\u4e00-\u9fff_-]'),
      '_',
    );
    final result = await FilePicker.saveFile(
      fileName: '$name.${p.zipped ? 'zip' : 'json'}',
      bytes: p.raw,
      mimeType: p.zipped ? 'application/zip' : 'application/json',
    );
    if (result != null) _notice('已保存加密原包');
  }

  Future<void> _share() async {
    final base = ShareScope.read(context).base;
    final client = ShareClient(baseProvider: () => base);
    final file = File('${(await _dir()).path}/${pack!.id}.pack.share');
    if (!client.configured) throw const FormatException('请先在设置中填写分享地址');
    if (shared != null) {
      if (shared!['base'] != base) throw const FormatException('请切回创建分享时的服务器');
      if (!await _confirm('撤销备团分享？', '已下载的副本不受影响。')) return;
      await client.remove(shared!['id'], shared!['token']);
      if (await file.exists()) await file.delete();
      shared = null;
      return;
    }
    if (!await _confirm('创建备团分享链接？', '上传加密原包至 $base 。主持人恢复码和本机解锁记录不会上传。')) {
      return;
    }
    final r = await client.upload(pack!.raw);
    final record = {
      'id': r.id,
      'url': r.url,
      'token': r.delToken,
      'base': base,
    };
    try {
      await file.writeAsString(jsonEncode(record), flush: true);
    } catch (_) {
      await client.remove(r.id, r.delToken);
      rethrow;
    }
    shared = record;
    await _copy(r.url);
  }

  Future<void> _remove(File f) async {
    if (await File('${f.path}.share').exists()) {
      throw const FormatException('请以主持人身份撤销分享后再移除，以免遗失撤销凭据');
    }
    if (!await _confirm('移除本机资料？', '这会移除本机的备团包和解锁进度。')) return;
    for (final suffix in ['', '.name', '.codes']) {
      final item = File(f.path + suffix);
      if (await item.exists()) await item.delete();
    }
    await _refresh();
  }

  Widget _field(TextEditingController c, String label, {bool hide = false}) =>
      TextField(
        controller: c,
        obscureText: hide,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: IconButton(
            icon: const Icon(Icons.content_paste),
            onPressed: () async {
              final v = await Clipboard.getData(Clipboard.kTextPlain);
              if (mounted) c.text = v?.text?.trim() ?? '';
            },
          ),
        ),
      );
  List<Widget> _library() => [
    SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: false, label: Text('玩家')),
        ButtonSegment(value: true, label: Text('主持人')),
      ],
      selected: {keeper},
      onSelectionChanged: (v) => setState(() {
        keeper = v.first;
        secret.clear();
        error = '';
      }),
    ),
    Text(keeper ? '输入独立恢复码，查看底稿、复制口令或重新分享。' : '导入同一份备团包，使用主持人发来的编号和密码逐条解锁。'),
    if (keeper) _field(secret, '主持人恢复码', hide: true),
    _field(link, '完整的备团包分享链接'),
    FilledButton.icon(
      onPressed: () => _run(() => _open(downloadPrepBytes(link.text))),
      icon: const Icon(Icons.link),
      label: const Text('从链接导入'),
    ),
    OutlinedButton.icon(
      onPressed: () => _run(() => _open(pickPackBytes())),
      icon: const Icon(Icons.folder_open),
      label: const Text('导入 JSON 或 ZIP'),
    ),
    const Divider(),
    Text('本机备团包 · ${docs.length}'),
    for (final f in docs)
      Card(
        child: ListTile(
          leading: const Icon(Icons.menu_book),
          title: FutureBuilder<String>(
            future: File('${f.path}.name').readAsString(),
            builder: (_, s) => Text(s.data ?? '打开备团包'),
          ),
          onTap: () => _run(() => _open(f.readAsBytes(), saved: true)),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: '移除',
            onPressed: () => _run(() => _remove(f)),
          ),
        ),
      ),
  ];
  Widget _entry(Map row) {
    final n = keeper ? row['ticket'] : row['n'];
    final show =
        keeper &&
        n != null &&
        row['pin'] != null &&
        row['privateOnly'] != true &&
        row['referenceOnly'] != true;
    return Card(
      child: ExpansionTile(
        title: Text('${n == null ? '' : '$n · '}${row['name'] ?? ''}'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final k
              in keeper ? ['desc', 'secret', 'rp', 'publicText'] : ['desc'])
            if (row[k] != null && row[k] != '')
              SelectableText(
                '${k == 'secret'
                    ? '主持人秘密 · '
                    : k == 'publicText'
                    ? '公开文字 · '
                    : ''}${row[k]}\n',
              ),
          if (show)
            OutlinedButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('复制编号和密码'),
              onPressed: () => _copy('$n#${row['pin']}'),
            ),
          if (!keeper && row['pictures'] is List)
            for (final img in row['pictures'])
              if (img is String)
                InteractiveViewer(
                  maxScale: 5,
                  child: Image.memory(
                    base64Url.decode(base64Url.normalize(img)),
                    cacheWidth: 1200,
                    errorBuilder: (_, _, _) => const Text('图片无法打开'),
                  ),
                ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = pack;
    final entries = keeper
        ? (host?['items'] as List? ?? const [])
        : unlocked.values.toList();
    final items = p == null
        ? _library()
        : [
            Text(
              '${p.title} · ${p.system == 'coc7' ? 'CoC 7' : 'D&D 5E'}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (keeper) ...[
              const Text('主持人资料 · 请勿在投屏时打开。重新导出会保留原格式及全部条目密码。'),
              Wrap(
                spacing: 10,
                children: [
                  OutlinedButton(
                    onPressed: () => _run(_export),
                    child: Text(p.zipped ? '导出带图 ZIP' : '导出 JSON'),
                  ),
                  if (shared != null)
                    FilledButton(
                      onPressed: () => _copy(shared!['url']),
                      child: const Text('复制分享链接'),
                    ),
                  TextButton(
                    onPressed: () => _run(_share),
                    child: Text(shared == null ? '创建分享链接' : '撤销分享'),
                  ),
                ],
              ),
            ] else ...[
              Text('已解锁 ${unlocked.length} / ${p.entries.length}'),
              _field(code, '编号#密码', hide: true),
              FilledButton(
                onPressed: () => _run(_unlock),
                child: const Text('解锁资料'),
              ),
            ],
          ];
    void back() {
      if (busy || pack == null) return;
      setState(() {
        pack = null;
        host = null;
        error = '';
        code.clear();
        unlocked.clear();
      });
    }

    return PopScope(
      canPop: !busy && p == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            p == null
                ? '备团包与口令'
                : keeper
                ? '主持人资料'
                : '玩家手册',
          ),
          leading: p == null ? null : BackButton(onPressed: busy ? null : back),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (busy) const LinearProgressIndicator(),
              if (error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: ListView.builder(
                    key: ValueKey(p?.id ?? "shelf"),
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length + (p == null ? 0 : entries.length),
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: i < items.length
                          ? items[i]
                          : _entry(entries[i - items.length]),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
