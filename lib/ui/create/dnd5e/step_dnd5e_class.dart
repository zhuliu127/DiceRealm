// ============================================================
// step_dnd5e_class.dart — D&D 5e 向导第 3 步：选择职业与职业技能
// ============================================================

import 'package:flutter/material.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../../theme.dart';
import '../../widgets.dart';

class StepDnd5eClass extends StatelessWidget {
  const StepDnd5eClass({
    super.key,
    required this.draft,
    required this.onChanged,
  });

  final Character draft;
  final VoidCallback onChanged;

  Map<String, Object?> get _d => dnd5eData(draft);

  void _selectClass(Dnd5eClassDef cls) {
    if (_d['classId'] == cls.id) return;
    _d['bgReplacementSkills'] = <String>[];
    _d['classId'] = cls.id;
    _d['subclassId'] = (cls.subclassLevel == 1 && cls.subclasses.isNotEmpty)
        ? cls.subclasses.first.id
        : '';
    _d['fightingStyle'] =
        dnd5eHasFightingStyleAt(cls, dnd5eLevelOf(draft)) &&
            cls.fightingStyleChoices.isNotEmpty
        ? cls.fightingStyleChoices.first
        : '';
    _d['classSkillPicks'] = <String>[];
    _d['expertiseSkills'] = <String>[];
    // 保留旧法术，交由战斗页列出冲突、逐个移除。
    recalcDnd5e(draft);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final cls = dnd5eClassById(jsStr(_d['classId']));
    final lv = dnd5eLevelOf(draft);
    final classPicks = asList(_d['classSkillPicks']).map(jsStr).toList();
    final race = dnd5eRaceById(jsStr(_d['raceId']));
    final sub = dnd5eSubraceById(race, jsStr(_d['subraceId']));
    final raceSkills = <String>{
      if (race != null) ...race.skillProficiencies,
      if (sub != null) ...sub.skillProficiencies,
      ...asList(_d['raceSkillPicks']).map(jsStr),
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        Text(
          '职业是 D&D 角色的核心：它决定了生命骰大小、豁免熟练、战斗与施法能力、以及本职技能熟练项。',
          style: TextStyle(
            fontSize: 12.5,
            color: Palette.textMute,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 12),
        for (final c in dnd5eClasses) ...<Widget>[
          _ClassCard(
            cls: c,
            selected: cls?.id == c.id,
            onTap: () => _selectClass(c),
          ),
          const SizedBox(height: 8),
        ],
        if (cls != null) ...<Widget>[
          const SizedBox(height: 8),
          SectionCard(
            title: '${cls.name}（${cls.enName}）职业特性与熟练',
            subtitle:
                '生命骰 1d${cls.hitDie} · 主属性 ${cls.primaryAbilities.map(dnd5eAbilityName).join(' / ')}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                KeyValueRow(
                  '豁免熟练',
                  cls.savingThrows.map(dnd5eAbilityName).join('、'),
                ),
                KeyValueRow(
                  '护甲熟练',
                  cls.armorProficiencies.isEmpty
                      ? '无'
                      : cls.armorProficiencies.join('、'),
                ),
                KeyValueRow('武器熟练', cls.weaponProficiencies.join('、')),
                if (cls.spellcastingAbility.isNotEmpty)
                  KeyValueRow(
                    '施法关键属性',
                    '${dnd5eAbilityName(cls.spellcastingAbility)}（${cls.casterType == 'pact'
                        ? '契约魔法'
                        : cls.casterType == 'half'
                        ? '半施法者，2级解锁'
                        : '全施法者'}）',
                  ),
                const SizedBox(height: 10),
                if (cls.subclasses.isNotEmpty) ...<Widget>[
                  FieldLabel(
                    '${cls.subclassLabel}${lv < cls.subclassLevel ? '（${cls.subclassLevel}级正式解锁，当前可预选）' : ''}',
                    required: lv >= cls.subclassLevel,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final sc in cls.subclasses)
                        ChoiceChip(
                          showCheckmark: false,
                          key: Key('dnd_subclass_${sc.id}'),
                          label: Text(sc.name),
                          selected: jsStr(_d['subclassId']) == sc.id,
                          onSelected: (_) {
                            _d['subclassId'] = sc.id;
                            recalcDnd5e(draft);
                            onChanged();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                if (dnd5eHasFightingStyleAt(cls, lv)) ...<Widget>[
                  FieldLabel('选择战斗风格', required: true),
                  DropdownButtonFormField<String>(
                    initialValue:
                        cls.fightingStyleChoices.contains(
                          jsStr(_d['fightingStyle']),
                        )
                        ? jsStr(_d['fightingStyle'])
                        : cls.fightingStyleChoices.first,
                    isExpanded: true,
                    items: <DropdownMenuItem<String>>[
                      for (final fs in cls.fightingStyleChoices)
                        DropdownMenuItem<String>(value: fs, child: Text(fs)),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _d['fightingStyle'] = v;
                      recalcDnd5e(draft);
                      onChanged();
                    },
                  ),
                  const SizedBox(height: 12),
                ] else if (cls.hasFightingStyle) ...<Widget>[
                  Text(
                    '战斗风格将在 ${cls.id == 'fighter' ? 1 : 2} 级解锁。',
                    style: TextStyle(fontSize: 12.5, color: Palette.textMute),
                  ),
                  const SizedBox(height: 12),
                ],
                FieldLabel(
                  '本职技能熟练（需选 ${cls.skillCount} 项，已选 ${classPicks.length} / ${cls.skillCount}）',
                  hint: cls.anySkill ? '吟游诗人可任选任意技能' : '仅限该职业可选列表（已排除种族自带）',
                  required: true,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final sk in dnd5eSkills)
                      if (cls.anySkill || cls.skillChoices.contains(sk.id))
                        FilterChip(
                          showCheckmark: false,
                          key: Key('dnd_cls_skill_${sk.id}'),
                          label: Text(
                            raceSkills.contains(sk.id)
                                ? '${sk.name}（种族已有）'
                                : '${sk.name}(${dnd5eAbilityAbbr(sk.ability)})',
                          ),
                          selected: classPicks.contains(sk.id),
                          onSelected:
                              raceSkills.contains(sk.id) &&
                                  !classPicks.contains(sk.id)
                              ? null
                              : (sel) {
                                  final next = List<String>.from(classPicks);
                                  if (sel) {
                                    if (next.length >= cls.skillCount) {
                                      next.removeAt(0);
                                    }
                                    next.add(sk.id);
                                  } else {
                                    next.remove(sk.id);
                                  }
                                  _d['classSkillPicks'] = next;
                                  _d['bgReplacementSkills'] = <String>[];
                                  recalcDnd5e(draft);
                                  onChanged();
                                },
                        ),
                  ],
                ),
                const SizedBox(height: 12),
                FieldLabel('$lv级已解锁的职业特性'),
                for (final f in dnd5eUnlockedFeatures(draft))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 12,
                          color: Palette.textDim,
                          height: 1.5,
                        ),
                        children: <InlineSpan>[
                          TextSpan(
                            text: '${f.name}（${f.level}级）：',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Palette.goldStr,
                            ),
                          ),
                          TextSpan(text: f.desc),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({
    required this.cls,
    required this.selected,
    required this.onTap,
  });

  final Dnd5eClassDef cls;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('dnd_class_${cls.id}'),
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: selected ? Palette.goldSoft : Palette.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(
              color: selected ? Palette.gold : Palette.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          cls.name,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            fontFamily: serifFamily,
                            color: selected ? Palette.goldStr : Palette.text,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Pill(
                          text: 'd${cls.hitDie}',
                          color: selected ? Palette.goldStr : Palette.textDim,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          cls.enName,
                          style: TextStyle(
                            fontSize: 11,
                            color: Palette.textMute,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      cls.summary,
                      style: TextStyle(fontSize: 12, color: Palette.textDim),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '推荐主属性：${cls.primaryAbilities.map(dnd5eAbilityName).join('、')} · 技能选 ${cls.skillCount} 项',
                      style: TextStyle(fontSize: 11, color: Palette.goldStr),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
