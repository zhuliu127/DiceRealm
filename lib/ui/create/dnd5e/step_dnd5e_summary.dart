// ============================================================
// step_dnd5e_summary.dart — D&D 5e 向导最后一步：角色卡总览与保存
// ============================================================

import 'package:flutter/material.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../../theme.dart';
import '../../art.dart';
import '../../../repo/avatar_thumb.dart' show avatarValueOf;
import '../../widgets/avatar_picker.dart' show AvatarThumb;
import '../../share_panel.dart';
import '../../widgets.dart';

class StepDnd5eSummary extends StatelessWidget {
  const StepDnd5eSummary({super.key, required this.draft, this.onJumpTo});

  final Character draft;
  final void Function(String stepId)? onJumpTo;

  @override
  Widget build(BuildContext context) {
    final d = dnd5eData(draft);
    final der = draft.derivedStats;
    final mods = asMap(der['modifiers']);
    final saves = asMap(der['savingThrows']);
    final saveProfs = asList(der['saveProficiencies']).map(jsStr).toSet();
    final checks = dnd5eCheckList(draft);
    final okCount = checks.where((c) => c.ok).length;
    final lv = dnd5eLevelOf(draft);
    final raceName = jsStr(draft.basicInfo['raceName']);
    final className = jsStr(draft.basicInfo['className']);
    final bgName = jsStr(draft.basicInfo['backgroundName']);
    final align = jsStr(d['alignment']);
    final profSkills = asList(draft.raw['skills'])
        .map(asMap)
        .where((s) => s['proficient'] == true)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        Center(
          child: avatarValueOf(draft.raw['avatar']) != null
              ? AvatarThumb(
                  relPath: avatarValueOf(draft.raw['avatar']),
                  size: 76,
                  name: draft.characterName,
                )
              : SizedBox(
                  width: 72,
                  height: 72,
                  child: ArtImage(Art.wizardDone, fit: BoxFit.contain),
                ),
        ),
        const SizedBox(height: 2),
        SectionCard(
          title: draft.characterName.isEmpty ? '无名冒险者' : draft.characterName,
          subtitle:
              'Lv.$lv ${raceName.isEmpty ? '未选种族' : raceName} · '
              '${className.isEmpty ? '未选职业' : className}'
              '${bgName.isEmpty ? '' : ' · $bgName'}'
              '${align.isEmpty ? '' : ' · $align'}',
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: StatTile(
                      label: '生命上限 HP',
                      value: '${jsNum(der['maxHP'])}',
                      color: Palette.danger,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: '护甲等级 AC',
                      value: '${jsNum(der['ac'])}',
                      color: Palette.gold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: '先攻',
                      value: dnd5eSigned(jsNum(der['initiative'])),
                      color: Palette.teal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: StatTile(
                      label: '熟练加值',
                      value: dnd5eSigned(jsNum(der['proficiencyBonus'])),
                      compact: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: '速度',
                      value: '${jsNum(der['speed'])} 尺',
                      compact: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: '生命骰',
                      value: jsStr(der['hitDice']),
                      compact: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatTile(
                      label: '被动察觉',
                      value: '${jsNum(der['passivePerception'])}',
                      compact: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '六维属性与豁免',
          child: Column(
            children: <Widget>[
              for (var i = 0; i < dnd5eAbilityKeys.length; i += 3)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: <Widget>[
                      for (
                        var j = i;
                        j < i + 3 && j < dnd5eAbilityKeys.length;
                        j++
                      ) ...<Widget>[
                        if (j > i) const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Palette.surface2,
                              borderRadius: BorderRadius.circular(Radii.sm),
                              border: Border.all(color: Palette.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${dnd5eAbilityName(dnd5eAbilityKeys[j])} ${dnd5eAbilityAbbr(dnd5eAbilityKeys[j])}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: Palette.textMute,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${jsNum(draft.attributes[dnd5eAbilityKeys[j]])} (${dnd5eSigned(jsNum(mods[dnd5eAbilityKeys[j]]))})',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Palette.text,
                                  ),
                                ),
                                Text(
                                  '${saveProfs.contains(dnd5eAbilityKeys[j]) ? '● ' : ''}豁免 ${dnd5eSigned(jsNum(saves[dnd5eAbilityKeys[j]]))}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color:
                                        saveProfs.contains(dnd5eAbilityKeys[j])
                                        ? Palette.goldStr
                                        : Palette.textMute,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (profSkills.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: '已熟练技能（${profSkills.length} 项）',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final s in profSkills)
                  Pill(
                    text:
                        '${s['expertise'] == true ? '◆ ' : ''}${jsStr(s['name'])} ${dnd5eSigned(jsNum(s['total']))}',
                    color: Palette.goldStr,
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        SectionCard(
          title: '完成度检查',
          subtitle: '$okCount / ${checks.length} 项通过 · 点右侧「去修复」可直接返回对应步骤',
          child: Column(
            children: <Widget>[
              for (final c in checks)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        c.ok ? Icons.check_circle_outline : Icons.error_outline,
                        size: 15,
                        color: c.ok ? Palette.success : Palette.danger,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              c.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.ok ? Palette.textDim : Palette.text,
                              ),
                            ),
                            if (!c.ok && c.detail.isNotEmpty)
                              Text(
                                c.detail,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Palette.danger,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!c.ok && onJumpTo != null)
                        TextButton(
                          key: Key('fix_${c.label}'),
                          onPressed: () => onJumpTo!(c.stepId),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            '去修复 →',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SharePanel(card: draft),
      ],
    );
  }
}
