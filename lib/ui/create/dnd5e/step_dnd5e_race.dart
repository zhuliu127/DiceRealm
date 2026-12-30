// ============================================================
// step_dnd5e_race.dart — D&D 5e 向导第 2 步：选择种族与亚种
// ============================================================

import 'package:flutter/material.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../../theme.dart';
import '../../widgets.dart';

class StepDnd5eRace extends StatelessWidget {
  const StepDnd5eRace({
    super.key,
    required this.draft,
    required this.onChanged,
  });

  final Character draft;
  final VoidCallback onChanged;

  Map<String, Object?> get _d => dnd5eData(draft);

  void _selectRace(Dnd5eRaceDef r) {
    _d['raceId'] = r.id;
    _d['subraceId'] = r.subraces.isNotEmpty ? r.subraces.first.id : '';
    _d['raceBonusPicks'] = <String>[];
    _d['bgReplacementSkills'] = <String>[];
    _d['raceSkillPicks'] = <String>[];
    _d['raceCantrip'] = '';
    if (r.hasDragonAncestry && jsStr(_d['dragonAncestry']).isEmpty) {
      _d['dragonAncestry'] = dnd5eDragonAncestries.first;
    }
    recalcDnd5e(draft);
    onChanged();
  }

  void _selectSubrace(Dnd5eSubraceDef sr) {
    _d['subraceId'] = sr.id;
    _d['raceBonusPicks'] = <String>[];
    _d['bgReplacementSkills'] = <String>[];
    _d['raceSkillPicks'] = <String>[];
    recalcDnd5e(draft);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final race = dnd5eRaceById(jsStr(_d['raceId']));
    final sub = dnd5eSubraceById(race, jsStr(_d['subraceId']));
    final flexSlots = dnd5eFlexAbilitySlots(draft);
    final skillSlots = dnd5eRaceSkillSlots(draft);
    final bonusPicks = asList(_d['raceBonusPicks']).map(jsStr).toList();
    final skillPicks = asList(_d['raceSkillPicks']).map(jsStr).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        Text(
          '种族决定了角色的天赋属性加值、体型、移动速度、黑暗视觉与天生特质。',
          style: TextStyle(
            fontSize: 12.5,
            color: Palette.textMute,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 12),
        for (final r in dnd5eRaces) ...<Widget>[
          _RaceCard(
            race: r,
            selected: race?.id == r.id,
            onTap: () => _selectRace(r),
          ),
          const SizedBox(height: 8),
        ],
        if (race != null) ...<Widget>[
          const SizedBox(height: 8),
          SectionCard(
            title: '${race.name}（${race.enName}）详情',
            subtitle:
                '体型 ${race.size} · 速度 ${sub?.speedOverride ?? race.speed} 尺'
                '${(sub?.darkvisionOverride ?? race.darkvision) > 0 ? ' · 黑暗视觉 ${sub?.darkvisionOverride ?? race.darkvision} 尺' : ''}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (race.subraces.isNotEmpty) ...<Widget>[
                  FieldLabel('选择亚种', required: true),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final sr in race.subraces)
                        ChoiceChip(
                          showCheckmark: false,
                          key: Key('dnd_subrace_${sr.id}'),
                          label: Text(sr.name),
                          selected: sub?.id == sr.id,
                          onSelected: (_) => _selectSubrace(sr),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (race.hasDragonAncestry) ...<Widget>[
                  FieldLabel('龙裔血统（决定吐息伤害与抗性）', required: true),
                  DropdownButtonFormField<String>(
                    initialValue:
                        dnd5eDragonAncestries.contains(
                          jsStr(_d['dragonAncestry']),
                        )
                        ? jsStr(_d['dragonAncestry'])
                        : dnd5eDragonAncestries.first,
                    isExpanded: true,
                    items: <DropdownMenuItem<String>>[
                      for (final a in dnd5eDragonAncestries)
                        DropdownMenuItem<String>(value: a, child: Text(a)),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _d['dragonAncestry'] = v;
                      onChanged();
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                if (flexSlots > 0) ...<Widget>[
                  FieldLabel(
                    '自选属性 +1（已选 ${bonusPicks.length} / $flexSlots 项）',
                    hint:
                        '须选 $flexSlots 项不同的属性${race.id == 'half_elf' ? '（不能再选魅力）' : ''}',
                    required: true,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final k in dnd5eAbilityKeys)
                        if (!(race.id == 'half_elf' && k == 'cha'))
                          FilterChip(
                            showCheckmark: false,
                            key: Key('dnd_flex_attr_$k'),
                            label: Text('${dnd5eAbilityName(k)} +1'),
                            selected: bonusPicks.contains(k),
                            onSelected: (sel) {
                              final next = List<String>.from(bonusPicks);
                              if (sel) {
                                if (next.length >= flexSlots) {
                                  next.removeAt(0);
                                }
                                next.add(k);
                              } else {
                                next.remove(k);
                              }
                              _d['raceBonusPicks'] = next;
                              recalcDnd5e(draft);
                              onChanged();
                            },
                          ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (skillSlots > 0) ...<Widget>[
                  FieldLabel(
                    '种族自选技能熟练（已选 ${skillPicks.length} / $skillSlots 项）',
                    required: true,
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final sk in dnd5eSkills)
                        FilterChip(
                          showCheckmark: false,
                          key: Key('dnd_race_skill_${sk.id}'),
                          label: Text(sk.name),
                          selected: skillPicks.contains(sk.id),
                          onSelected: (sel) {
                            final next = List<String>.from(skillPicks);
                            if (sel) {
                              if (next.length >= skillSlots) next.removeAt(0);
                              next.add(sk.id);
                            } else {
                              next.remove(sk.id);
                            }
                            _d['bgReplacementSkills'] = <String>[];
                            _d['raceSkillPicks'] = next;
                            recalcDnd5e(draft);
                            onChanged();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (sub?.bonusCantrip == true) ...<Widget>[
                  FieldLabel('高等精灵天生戏法（选 1 个法师戏法）'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final sp in dnd5eSpells.where(
                        (s) => s.level == 0 && s.classes.contains('wizard'),
                      ))
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(sp.name),
                          selected: jsStr(_d['raceCantrip']) == sp.id,
                          onSelected: (_) {
                            _d['raceCantrip'] = sp.id;
                            onChanged();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                FieldLabel('种族与亚种特性'),
                for (final t in <Dnd5eTraitDef>[
                  ...race.traits,
                  if (sub != null) ...sub.traits,
                ])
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
                            text: '${t.name}：',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Palette.goldStr,
                            ),
                          ),
                          TextSpan(text: t.desc),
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

class _RaceCard extends StatelessWidget {
  const _RaceCard({
    required this.race,
    required this.selected,
    required this.onTap,
  });

  final Dnd5eRaceDef race;
  final bool selected;
  final VoidCallback onTap;

  String _bonusText() {
    final parts = <String>[];
    race.abilityBonuses.forEach((k, v) {
      parts.add('${dnd5eAbilityName(k)} +$v');
    });
    if (race.flexibleBonusCount > 0) {
      parts.add('自选 +1×${race.flexibleBonusCount}');
    }
    if (race.subraces.isNotEmpty) {
      parts.add('含亚种加值');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('dnd_race_${race.id}'),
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
                          race.name,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            fontFamily: serifFamily,
                            color: selected ? Palette.goldStr : Palette.text,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          race.enName,
                          style: TextStyle(
                            fontSize: 11,
                            color: Palette.textMute,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      race.summary,
                      style: TextStyle(fontSize: 12, color: Palette.textDim),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_bonusText()} · 速度 ${race.speed}尺',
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
