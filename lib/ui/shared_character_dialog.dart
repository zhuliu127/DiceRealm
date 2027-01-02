import 'package:flutter/material.dart';

import '../repo/shared_character.dart';

/// Ask before writing. The raw URL is local to this dialog and never logged.
class SharedCharacterDialog extends StatefulWidget {
  const SharedCharacterDialog({super.key, this.reader});
  final Future<SharedCharacter> Function(String)? reader;

  @override
  State<SharedCharacterDialog> createState() => _SharedCharacterDialogState();
}

class _SharedCharacterDialogState extends State<SharedCharacterDialog> {
  final _input = TextEditingController();
  SharedCharacter? _card;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final value = _input.text.trim();
      final result = await (widget.reader ?? readCharacterLink)(value);
      if (mounted) {
        setState(() {
          _card = result;
          _input.clear();
        });
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _error =
              e.source == null &&
                  e.message.length < 100 &&
                  !e.message.contains('://')
              ? e.message
              : '请检查分享链接和角色格式';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = '未读取到角色，请检查链接、服务与网络';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    return AlertDialog(
      title: Text(card == null ? '导入角色链接' : '导入角色副本？'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: card == null
            ? [
                const Text('支持骰境与雾灯的 CoC 7、D&D 5E 角色卡。请保留链接中 # 后的密钥。'),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('shared_character_url'),
                  controller: _input,
                  enabled: !_loading,
                  minLines: 2,
                  maxLines: 4,
                  keyboardType: TextInputType.url,
                  enableSuggestions: false,
                  autocorrect: false,
                  enableIMEPersonalizedLearning: false,
                  decoration: InputDecoration(
                    labelText: '角色卡分享链接',
                    hintText: '粘贴完整链接',
                    border: const OutlineInputBorder(),
                    errorText: _error,
                    errorMaxLines: 4,
                  ),
                ),
                if (_loading) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  const Text('正在读取角色…'),
                ],
              ]
            : [
                Text(
                  card.name,
                  style: Theme.of(context).textTheme.titleLarge,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(card.description),
                const SizedBox(height: 16),
                const Text('导入后会按角色所属规则重新计算派生数值。'),
                const SizedBox(height: 10),
                const Text('将保存为新角色，不覆盖已有同名卡。'),
              ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('shared_character_submit'),
          onPressed: _loading
              ? null
              : card == null
              ? _read
              : () => Navigator.pop(context, card),
          child: Text(card == null ? '读取角色' : '确认导入'),
        ),
      ],
    );
  }
}
