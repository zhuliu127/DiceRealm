// ============================================================
// step_dnd5e_background.dart — D&D 5e 向导第 5 步：角色背景、技能总览与个性
//
// 也支持 embedded: true 内嵌到已保存角色卡编辑页。
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../../theme.dart';
import '../../widgets.dart';
import '../../notice.dart';

class StepDnd5eBackground extends StatefulWidget {
  const StepDnd5eBackground({
    super.key,
    required this.draft,
    required this.onChanged,
    this.embedded = false,
  });

  final Character draft;
  final VoidCallback onChanged;
  final bool embedded;

  @override
  State<StepDnd5eBackground> createState() => _StepDnd5eBackgroundState();
}

class _StepDnd5eBackgroundState extends State<StepDnd5eBackground> {
  late final TextEditingController _desc;
  late final TextEditingController _traits;
  late final TextEditingController _ideals;
  late final TextEditingController _bonds;
  late final TextEditingController _flaws;
  late final TextEditingController _story;

  Character get _c => widget.draft;
  Map<String, Object?> get _d => dnd5eData(_c);

  @override
  void initState() {
    super.initState();
    _desc = TextEditingController(text: _clean('description'));
    _traits = TextEditingController(text: _clean('traits'));
    _ideals = TextEditingController(text: _clean('ideology'));
    _bonds = TextEditingController(text: _clean('significantPeople'));
    _flaws = TextEditingController(text: _clean('flaws'));
    _story = TextEditingController(text: _clean('backstory'));
  }

  String _clean(String k) {
    final s = jsStr(_c.background[k] ?? '');
    return s == 'null' ? '' : s;
  }

  @override
  void dispose() {
    _desc.dispose();
    _traits.dispose();
    _ideals.dispose();
    _bonds.dispose();
    _flaws.dispose();
    _story.dispose();
    super.dispose();
  }

  void _selectBackground(Dnd5eBackgroundDef bg) {
    _d['backgroundId'] = bg.id;
    _d['bgReplacementSkills'] = <String>[];
    recalcDnd5e(_c);
    widget.onChanged();
  }

  void _fillPersonalityPreset(Dnd5eBackgroundDef bg) {
    final rng = math.Random();
    String pick(List<String> list) =>
        list.isEmpty ? '' : list[rng.nextInt(list.length)];
    final t = pick(bg.sampleTraits);
    final i = pick(bg.sampleIdeals);
    final b = pick(bg.sampleBonds);
    final f = pick(bg.sampleFlaws);
    final d = pick(<String>[
      '${bg.summary}；${bg.gear.isNotEmpty ? '随身带着${bg.gear.first}' : '衣着朴素'}，目光沉稳。',
      '一身${bg.gear.isNotEmpty ? bg.gear.first : '旅人'}装束，${bg.summary}。',
    ]);
    final s = pick(<String>[
      '曾以「${bg.name}」的身份度过多年：${bg.summary}。如今，为了追寻自己的使命，踏上了冒险之路。',
      '你曾在「${bg.name}」的岁月里成长：${bg.summary}。为了追寻自己的信念，你背起行囊，踏上冒险之路。',
    ]);

    _desc.text = d;
    _traits.text = t;
    _ideals.text = i;
    _bonds.text = b;
    _flaws.text = f;
    _story.text = s;
    _c.background['description'] = d;
    _c.background['traits'] = t;
    _c.background['ideology'] = i;
    _c.background['significantPeople'] = b;
    _c.background['flaws'] = f;
    _c.background['backstory'] = s;
    widget.onChanged();
    ScaffoldMessenger.of(context)
        .showSlot(SnackBar(content: Text('已填入「${bg.name}」推荐性格与背景设定')));
  }

  @override
  Widget build(BuildContext context) {
    final bg = dnd5eBackgroundById(jsStr(_d['backgroundId']));
    final cls = dnd5eClassById(jsStr(_d['classId']));
    final overlaps = dnd5eBackgroundOverlaps(_c);
    final reps = asList(_d['bgReplacementSkills']).map(jsStr).toList();
    final profSet = dnd5eProficientSkills(_c);
    final expList = asList(_d['expertiseSkills']).map(jsStr).toList();
    final expLimit = dnd5eExpertiseLimit(_c);

    final children = <Widget>[
      SectionCard(
        title: '角色背景（Background）',
        subtitle: '提供 2 项固定技能熟练、背景特长与初始行囊',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final b in dnd5eBackgrounds)
                  ChoiceChip(
                    showCheckmark: false,
                    key: Key('dnd_bg_${b.id}'),
                    label: Text(b.name),
                    selected: bg?.id == b.id,
                    onSelected: (_) => _selectBackground(b),
                  ),
              ],
            ),
            if (bg != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                bg.summary,
                style: TextStyle(fontSize: 12.5, color: Palette.textDim),
              ),
              const SizedBox(height: 6),
              KeyValueRow(
                '授予技能',
                bg.skills.map((id) => dnd5eSkillById(id)?.name ?? id).join('、'),
              ),
              if (bg.tools.isNotEmpty) KeyValueRow('工具熟练', bg.tools.join('、')),
              if (bg.extraLanguages > 0)
                KeyValueRow('额外语言', '${bg.extraLanguages} 种自选语言'),
              KeyValueRow('背景特性', '${bg.featureName}：${bg.featureDesc}'),
            ],
            if (overlaps.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              FieldLabel(
                '技能重复替换（需选 ${overlaps.length} 项，已选 ${reps.length} 项）',
                hint: '规则书规定：背景技能与种族/职业重复时，可改选任意其它技能',
                required: true,
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final sk in dnd5eSkills)
                    if (!profSet.contains(sk.id) || reps.contains(sk.id))
                      FilterChip(
                        key: Key('bg_replace_${sk.id}'),
                        showCheckmark: false,
                        label: Text(sk.name),
                        selected: reps.contains(sk.id),
                        onSelected: (sel) {
                          final next = List<String>.from(reps);
                          if (sel) {
                            if (next.length >= overlaps.length) {
                              next.removeAt(0);
                            }
                            next.add(sk.id);
                          } else {
                            next.remove(sk.id);
                          }
                          _d['bgReplacementSkills'] = next;
                          recalcDnd5e(_c);
                          widget.onChanged();
                        },
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
      if (expLimit > 0) ...<Widget>[
        const SizedBox(height: 12),
        SectionCard(
          title: '${cls?.name ?? ''}专精（Expertise）',
          subtitle:
              '从已熟练的技能中选 $expLimit 项，熟练加值翻倍（已选 ${expList.length}/$expLimit）',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final id in profSet)
                FilterChip(
                  showCheckmark: false,
                  label: Text(dnd5eSkillById(id)?.name ?? id),
                  selected: expList.contains(id),
                  onSelected: (sel) {
                    final next = List<String>.from(expList);
                    if (sel) {
                      if (next.length >= expLimit) next.removeAt(0);
                      next.add(id);
                    } else {
                      next.remove(id);
                    }
                    _d['expertiseSkills'] = next;
                    recalcDnd5e(_c);
                    widget.onChanged();
                  },
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      SectionCard(
        title: '18 项技能熟练总览',
        subtitle: '金色标记为已熟练（含熟练加值），双星为专精',
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final sRaw in _c.skills) ...<Widget>[
              Builder(
                builder: (_) {
                  final s = asMap(sRaw);
                  final prof = s['proficient'] == true;
                  final exp = s['expertise'] == true;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: prof ? Palette.goldSoft : Palette.surface2,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: prof ? Palette.gold : Palette.border,
                      ),
                    ),
                    child: Text(
                      '${exp ? '◆ ' : (prof ? '● ' : '')}${jsStr(s['name'])} ${dnd5eSigned(jsNum(s['total']))}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: prof ? FontWeight.w700 : FontWeight.w400,
                        color: prof ? Palette.goldStr : Palette.textMute,
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '性格与背景故事',
        subtitle: '全部选填，可点击右上按钮自动生成参考个性',
        trailing: bg == null
            ? null
            : TextButton.icon(
                key: const Key('dnd_fill_personality'),
                onPressed: () => _fillPersonalityPreset(bg),
                icon: const Icon(Icons.auto_awesome, size: 15),
                label: const Text('随机参考', style: TextStyle(fontSize: 12)),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            FieldLabel('外貌特征'),
            TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(hintText: '身高、体态、着装与标志性特征…'),
              onChanged: (v) {
                _c.background['description'] = v;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 10),
            FieldLabel('性格特征（Traits）'),
            TextField(
              controller: _traits,
              maxLines: 2,
              decoration: const InputDecoration(hintText: '说话风格、小习惯或待人接物方式…'),
              onChanged: (v) {
                _c.background['traits'] = v;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 10),
            FieldLabel('理想（Ideals）'),
            TextField(
              controller: _ideals,
              decoration: const InputDecoration(hintText: '驱动你冒险的核心信念…'),
              onChanged: (v) {
                _c.background['ideology'] = v;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 10),
            FieldLabel('牵绊（Bonds）'),
            TextField(
              controller: _bonds,
              decoration: const InputDecoration(hintText: '重要的人、地点、组织或誓言…'),
              onChanged: (v) {
                _c.background['significantPeople'] = v;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 10),
            FieldLabel('缺陷（Flaws）'),
            TextField(
              controller: _flaws,
              decoration: const InputDecoration(hintText: '性格弱点、恐惧或难以克服的执念…'),
              onChanged: (v) {
                _c.background['flaws'] = v;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 10),
            FieldLabel('背景故事'),
            TextField(
              controller: _story,
              maxLines: 3,
              decoration: const InputDecoration(hintText: '你的过去与踏上冒险之路的契机…'),
              onChanged: (v) {
                _c.background['backstory'] = v;
                widget.onChanged();
              },
            ),
          ],
        ),
      ),
    ];

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: children,
    );
  }
}
