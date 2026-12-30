// ============================================================
// step_dnd5e_basics.dart — D&D 5e 向导第 1 步：基础资料、阵营与等级
// ============================================================

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../../repo/avatar_store.dart';
import '../../../theme.dart';
import '../../widgets.dart';
import '../../widgets/avatar_picker.dart';
import '../chargen_logic.dart' show normalizedGender;

class StepDnd5eBasics extends StatefulWidget {
  const StepDnd5eBasics({
    super.key,
    required this.draft,
    required this.onChanged,
  });

  final Character draft;
  final VoidCallback onChanged;

  @override
  State<StepDnd5eBasics> createState() => _StepDnd5eBasicsState();
}

class _StepDnd5eBasicsState extends State<StepDnd5eBasics> {
  late final TextEditingController _name;
  late final TextEditingController _player;
  late final TextEditingController _age;
  late final TextEditingController _genderCustom;
  String? _avatar;

  Character get _c => widget.draft;
  Map<String, Object?> get _d => dnd5eData(_c);

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _c.characterName);
    _player = TextEditingController(text: _c.playerName);
    final rawAge = _c.basicInfo['age'];
    _age = TextEditingController(
      text: rawAge == null || jsStr(rawAge) == 'null' ? '' : jsStr(rawAge),
    );
    _genderCustom = TextEditingController(
      text: jsStr(_c.basicInfo['genderCustom'] ?? ''),
    );
    _avatar = localAvatarRel(_c.raw['avatar']);
  }

  @override
  void dispose() {
    _name.dispose();
    _player.dispose();
    _age.dispose();
    _genderCustom.dispose();
    super.dispose();
  }

  void _setAvatar(String? rel) {
    _c.raw['avatar'] = rel ?? '';
    setState(() => _avatar = rel);
    widget.onChanged();
    unawaited(avatarStore.pruneExcept(_c.id, rel).catchError((Object _) => 0));
  }

  void _setLevel(int lv) {
    final next = lv.clamp(1, 20);
    if (_d['manualAsi'] != true) _d['autoAsi'] = true;
    _d['level'] = next;
    _c.basicInfo['level'] = next;
    recalcDnd5e(_c);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final lv = dnd5eLevelOf(_c);
    final pb = dnd5eProficiencyBonus(lv);
    final gender = normalizedGender(_c.basicInfo['gender']);
    final align = jsStr(_d['alignment']).isEmpty
        ? '中立善良'
        : jsStr(_d['alignment']);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        SectionCard(
          title: '冒险者档案',
          subtitle: 'D&D 第五版（5e）角色基础信息',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              FieldLabel('角色姓名', required: true),
              TextField(
                key: const Key('dnd_field_name'),
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: '例：艾拉瑞克·晨星'),
                onChanged: (v) {
                  _c.raw['characterName'] = v;
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 14),
              FieldLabel('玩家名称', required: true),
              TextField(
                key: const Key('dnd_field_player'),
                controller: _player,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: '你的名字'),
                onChanged: (v) {
                  _c.raw['playerName'] = v;
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 14),
              FieldLabel('性别'),
              SegmentedButton<String>(
                segments: const <ButtonSegment<String>>[
                  ButtonSegment<String>(value: '男', label: Text('男')),
                  ButtonSegment<String>(value: '女', label: Text('女')),
                  ButtonSegment<String>(value: '其他', label: Text('其他')),
                ],
                selected: <String>{gender},
                showSelectedIcon: false,
                onSelectionChanged: (v) {
                  _c.basicInfo['gender'] = v.first;
                  widget.onChanged();
                },
              ),
              if (gender == '其他') ...<Widget>[
                const SizedBox(height: 10),
                TextField(
                  controller: _genderCustom,
                  decoration: const InputDecoration(hintText: '自定义性别 / 代词'),
                  onChanged: (v) {
                    _c.basicInfo['genderCustom'] = v;
                    widget.onChanged();
                  },
                ),
              ],
              const SizedBox(height: 14),
              FieldLabel('年龄', hint: '选填，精灵/矮人等长寿种族可达数百年'),
              TextField(
                key: const Key('dnd_field_age'),
                controller: _age,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(hintText: '例：24（不填则自动保留空）'),
                onChanged: (v) {
                  final parsed = int.tryParse(v.trim());
                  _c.basicInfo['age'] = parsed ?? '';
                  _c.raw['age'] = _c.basicInfo['age'];
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 14),
              AvatarPicker(
                keyPrefix: 'dnd_avatar',
                value: _avatar,
                name: _c.characterName,
                cardId: _c.id,
                onChanged: _setAvatar,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '起始等级',
          subtitle: '标准建卡从 1 级起步；也可直接建高等级角色（1-20 级）',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  IconButton.outlined(
                    key: const Key('dnd_level_dec'),
                    onPressed: lv > 1 ? () => _setLevel(lv - 1) : null,
                    icon: const Icon(Icons.remove, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        Text(
                          'Lv.$lv',
                          key: const Key('dnd_level_text'),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Palette.goldStr,
                            fontFamily: serifFamily,
                          ),
                        ),
                        Text(
                          '熟练加值 ${dnd5eSigned(pb)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Palette.textMute,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.outlined(
                    key: const Key('dnd_level_inc'),
                    onPressed: lv < 20 ? () => _setLevel(lv + 1) : null,
                    icon: const Icon(Icons.add, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final preset in <int>[1, 3, 5, 10, 15, 20])
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text('$preset 级'),
                      selected: lv == preset,
                      onSelected: (_) => _setLevel(preset),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '九宫格阵营（Alignment）',
          subtitle: '体现角色的道德倾向（善良/中立/邪恶）与处世态度（守序/中立/混乱）',
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 2.5,
            children: <Widget>[
              for (final a in dnd5eAlignments)
                InkWell(
                  key: Key('dnd_align_$a'),
                  borderRadius: BorderRadius.circular(Radii.sm),
                  onTap: () {
                    _d['alignment'] = a;
                    _c.basicInfo['alignment'] = a;
                    widget.onChanged();
                  },
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: align == a ? Palette.goldSoft : Palette.surface2,
                      borderRadius: BorderRadius.circular(Radii.sm),
                      border: Border.all(
                        color: align == a ? Palette.gold : Palette.border,
                      ),
                    ),
                    child: Text(
                      a,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: align == a
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: align == a ? Palette.goldStr : Palette.textDim,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
