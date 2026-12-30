// ============================================================
// dnd5e_editors.dart — D&D 5e 角色卡详情页编辑区组件
//
// 用于 CardDetailPage 的 _editBody：
//   · Dnd5eBasicsStatusEditor：姓名、玩家、等级、阵营、HP、临时HP、身体状态、激励
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/character.dart';
import '../../domain/dnd5e/dnd5e_data.dart';
import '../../domain/dnd5e/dnd5e_rules.dart';
import '../../domain/js_compat.dart';
import '../../repo/avatar_store.dart';
import '../create/chargen_logic.dart' show normalizedGender;
import '../status_ops.dart' show bodyStates;
import '../widgets.dart';
import '../widgets/avatar_picker.dart';

class Dnd5eBasicsStatusEditor extends StatefulWidget {
  const Dnd5eBasicsStatusEditor({
    super.key,
    required this.card,
    required this.onChanged,
  });

  final Character card;
  final VoidCallback onChanged;

  @override
  State<Dnd5eBasicsStatusEditor> createState() =>
      _Dnd5eBasicsStatusEditorState();
}

class _Dnd5eBasicsStatusEditorState extends State<Dnd5eBasicsStatusEditor> {
  late final TextEditingController _name;
  late final TextEditingController _player;
  late final TextEditingController _age;
  late final TextEditingController _curHp;
  late final TextEditingController _tempHp;
  String? _avatar;

  Character get _c => widget.card;
  Map<String, Object?> get _d => dnd5eData(_c);

  @override
  void initState() {
    super.initState();
    _avatar = localAvatarRel(_c.raw['avatar']);
    _name = TextEditingController(text: _c.characterName);
    _player = TextEditingController(text: _c.playerName);
    final ageRaw = _c.basicInfo['age'];
    _age = TextEditingController(
      text: ageRaw == null || jsStr(ageRaw) == 'null' ? '' : jsStr(ageRaw),
    );
    _curHp = TextEditingController(text: '${jsNum(_c.status['currentHP'])}');
    _tempHp = TextEditingController(text: '${jsNum(_c.status['tempHP'])}');
  }

  @override
  void dispose() {
    _name.dispose();
    _player.dispose();
    _age.dispose();
    _curHp.dispose();
    _tempHp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lv = dnd5eLevelOf(_c);
    final maxHp = jsNum(_c.status['maxHP']);
    final align = jsStr(_d['alignment']).isEmpty
        ? '中立善良'
        : jsStr(_d['alignment']);
    final body = jsStr(_c.status['body']).isEmpty
        ? '正常'
        : jsStr(_c.status['body']);
    final gender = normalizedGender(_c.basicInfo['gender']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionCard(
          title: '基本资料与等级',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AvatarPicker(
                keyPrefix: 'dnd_edit_avatar',
                value: _avatar,
                name: _c.characterName,
                cardId: _c.id,
                onChanged: (rel) {
                  _c.raw['avatar'] = rel ?? '';
                  setState(() => _avatar = rel);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 12),
              FieldLabel('角色姓名', required: true),
              TextField(
                key: const Key('edit_field_name'),
                controller: _name,
                decoration: const InputDecoration(hintText: '角色姓名'),
                onChanged: (v) {
                  _c.raw['characterName'] = v;
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 10),
              FieldLabel('玩家名称'),
              TextField(
                key: const Key('edit_field_player'),
                controller: _player,
                decoration: const InputDecoration(hintText: '玩家名称'),
                onChanged: (v) {
                  _c.raw['playerName'] = v;
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const FieldLabel('等级'),
                        DropdownButtonFormField<int>(
                          key: const Key('dnd_edit_level'),
                          initialValue: lv,
                          isExpanded: true,
                          decoration: const InputDecoration(isDense: true),
                          items: <DropdownMenuItem<int>>[
                            for (var i = 1; i <= 20; i++)
                              DropdownMenuItem<int>(
                                value: i,
                                child: Text('Lv.$i'),
                              ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            if (_d['manualAsi'] != true &&
                                jsNum(_d['level']) < 4) {
                              _d['autoAsi'] = true;
                            }
                            _d['level'] = v;
                            _c.basicInfo['level'] = v;
                            recalcDnd5e(_c);
                            _curHp.text = '${jsNum(_c.status['currentHP'])}';
                            widget.onChanged();
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const FieldLabel('阵营'),
                        DropdownButtonFormField<String>(
                          key: const Key('dnd_edit_alignment'),
                          initialValue: dnd5eAlignments.contains(align)
                              ? align
                              : '中立善良',
                          isExpanded: true,
                          decoration: const InputDecoration(isDense: true),
                          items: <DropdownMenuItem<String>>[
                            for (final a in dnd5eAlignments)
                              DropdownMenuItem<String>(
                                value: a,
                                child: Text(a),
                              ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            _d['alignment'] = v;
                            _c.basicInfo['alignment'] = v;
                            widget.onChanged();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const FieldLabel('性别'),
                        SegmentedButton<String>(
                          segments: const <ButtonSegment<String>>[
                            ButtonSegment<String>(value: '男', label: Text('男')),
                            ButtonSegment<String>(value: '女', label: Text('女')),
                            ButtonSegment<String>(
                              value: '其他',
                              label: Text('其他'),
                            ),
                          ],
                          selected: <String>{gender},
                          showSelectedIcon: false,
                          onSelectionChanged: (v) {
                            _c.basicInfo['gender'] = v.first;
                            widget.onChanged();
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 88,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const FieldLabel('年龄'),
                        TextField(
                          controller: _age,
                          keyboardType: TextInputType.number,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(isDense: true),
                          onChanged: (v) {
                            final p = int.tryParse(v.trim());
                            _c.basicInfo['age'] = p ?? '';
                            _c.raw['age'] = _c.basicInfo['age'];
                            widget.onChanged();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '战斗状态与生命值',
          subtitle: '当前生命上限 $maxHp · 护甲等级 AC ${jsNum(_c.derivedStats['ac'])}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('dnd_edit_cur_hp'),
                      controller: _curHp,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: InputDecoration(
                        labelText: '当前 HP（上限 $maxHp）',
                        isDense: true,
                      ),
                      onChanged: (v) {
                        final p = int.tryParse(v.trim());
                        if (p != null) {
                          _c.status['currentHP'] = p.clamp(0, maxHp);
                          widget.onChanged();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      key: const Key('dnd_edit_temp_hp'),
                      controller: _tempHp,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: const InputDecoration(
                        labelText: '临时 HP',
                        isDense: true,
                      ),
                      onChanged: (v) {
                        _c.status['tempHP'] = int.tryParse(v.trim()) ?? 0;
                        widget.onChanged();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final s in bodyStates)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(s),
                      selected: body == s,
                      onSelected: (_) {
                        _c.status['body'] = s;
                        widget.onChanged();
                      },
                    ),
                ],
              ),
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '拥有激励点（Inspiration）',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                  Switch(
                    value: jsTruthy(_c.status['inspiration']),
                    onChanged: (v) {
                      _c.status['inspiration'] = v;
                      widget.onChanged();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
