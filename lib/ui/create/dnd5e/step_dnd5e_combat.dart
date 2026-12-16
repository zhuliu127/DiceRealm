// ============================================================
// step_dnd5e_combat.dart — D&D 5e 向导第 6 步：武器、护甲与法术
//
// 支持 embedded: true 内嵌到已保存角色卡编辑页。
// ============================================================

import 'package:flutter/material.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../../theme.dart';
import '../../widgets.dart';
import '../../notice.dart';

class StepDnd5eCombat extends StatefulWidget {
  const StepDnd5eCombat({
    super.key,
    required this.draft,
    required this.onChanged,
    this.embedded = false,
  });

  final Character draft;
  final VoidCallback onChanged;
  final bool embedded;

  @override
  State<StepDnd5eCombat> createState() => _StepDnd5eCombatState();
}

class _StepDnd5eCombatState extends State<StepDnd5eCombat> {
  Character get _c => widget.draft;
  Map<String, Object?> get _d => dnd5eData(_c);

  void _refresh() {
    recalcDnd5e(_c);
    if (mounted) setState(() {});
    widget.onChanged();
  }

  void _applyStarter() {
    applyDnd5eStarterKit(_c);
    if (mounted) setState(() {});
    widget.onChanged();
    ScaffoldMessenger.of(context).showSlot(
      const SnackBar(content: Text('已一键配置职业+背景初始武器、护甲、背包与推荐法术')),
    );
  }

  Future<void> _pickWeapon() async {
    final picked = await showModalBottomSheet<Dnd5eWeaponDef>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.surface,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        builder: (ctx, sc) => Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Text(
                'PHB 武器库（${dnd5eWeapons.length} 件）',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Palette.text,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: sc,
                itemCount: dnd5eWeapons.length,
                itemBuilder: (_, i) {
                  final w = dnd5eWeapons[i];
                  return ListTile(
                    title: Text('${w.name}（${w.category}）'),
                    subtitle: Text('${w.damage} · ${w.properties}'),
                    trailing: Text(w.cost, style: TextStyle(color: Palette.gold)),
                    onTap: () => Navigator.of(ctx).pop(w),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    asList(_c.raw['weapons']).add(<String, Object?>{
      'name': picked.name,
      'category': picked.category,
      'damage': picked.damage,
      'properties': picked.properties,
      'finesse': picked.finesse,
      'ranged': picked.ranged,
    });
    _refresh();
  }

  Future<void> _pickArmor() async {
    final picked = await showModalBottomSheet<Dnd5eArmorDef>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.surface,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        builder: (ctx, sc) => Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Text(
                'PHB 护甲表（${dnd5eArmors.length} 种）',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Palette.text,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: sc,
                itemCount: dnd5eArmors.length,
                itemBuilder: (_, i) {
                  final a = dnd5eArmors[i];
                  final dexTxt = a.maxDex < 0
                      ? '+敏捷'
                      : (a.maxDex == 0 ? '不加敏捷' : '+敏捷(上限${a.maxDex})');
                  return ListTile(
                    title: Text('${a.name}（${a.category}）'),
                    subtitle: Text(
                      '基础 AC ${a.baseAc} $dexTxt'
                      '${a.strReq > 0 ? ' · 需力量${a.strReq}' : ''}'
                      '${a.stealthDisadv ? ' · 隐匿劣势' : ''}',
                    ),
                    trailing: Text(a.cost, style: TextStyle(color: Palette.gold)),
                    onTap: () => Navigator.of(ctx).pop(a),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    // 默认把刚选的护甲设为穿戴中，其余护甲先卸下
    final armors = asList(_c.raw['armors']);
    for (final raw in armors) {
      asMap(raw)['equipped'] = false;
    }
    armors.add(<String, Object?>{
      'name': picked.name,
      'category': picked.category,
      'baseAc': picked.baseAc,
      'maxDex': picked.maxDex,
      'strReq': picked.strReq,
      'stealthDisadv': picked.stealthDisadv,
      'equipped': true,
    });
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cls = dnd5eClassById(jsStr(_d['classId']));
    final der = _c.derivedStats;
    final weapons = asList(_c.raw['weapons']);
    final armors = asList(_c.raw['armors']);
    final shield = jsTruthy(_d['shieldEquipped']);
    final isCaster = cls != null && cls.spellcastingAbility.isNotEmpty;
    final cantrips = asList(_d['cantrips']).map(jsStr).toList();
    final spells = asList(_d['spells']).map(jsStr).toList();
    final lv = dnd5eLevelOf(_c);
    final slots = asMap(der['spellSlots']);

    final children = <Widget>[
      if (!widget.embedded) ...<Widget>[
        FilledButton.tonalIcon(
          key: const Key('dnd_starter_kit_btn'),
          onPressed: _applyStarter,
          icon: const Icon(Icons.auto_fix_high, size: 17),
          label: const Text('一键领取职业与背景初始推荐装备 / 法术'),
        ),
        const SizedBox(height: 12),
      ],
      SectionCard(
        title: '防御与护甲等级（AC ${jsNum(der['ac'])}）',
        subtitle: '先攻 ${dnd5eSigned(jsNum(der['initiative']))} · 生命上限 ${jsNum(der['maxHP'])} · 速度 ${jsNum(der['speed'])} 尺',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text('持盾（盾牌 AC +2）', style: TextStyle(fontSize: 13.5)),
                ),
                Switch(
                  value: shield,
                  onChanged: (v) {
                    _d['shieldEquipped'] = v;
                    _refresh();
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (armors.isEmpty)
              Text(
                '当前未穿戴护甲（按无甲 / 职业特性自动计算 AC）',
                style: TextStyle(fontSize: 12, color: Palette.textMute),
              )
            else
              for (var i = 0; i < armors.length; i++) ...<Widget>[
                Builder(builder: (_) {
                  final a = asMap(armors[i]);
                  final eq = a['equipped'] != false;
                  return Row(
                    children: <Widget>[
                      Checkbox(
                        value: eq,
                        onChanged: (v) {
                          if (v == true) {
                            for (final r in armors) {
                              asMap(r)['equipped'] = false;
                            }
                          }
                          a['equipped'] = v ?? false;
                          _refresh();
                        },
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${jsStr(a['name'])}（${jsStr(a['category'])}）',
                              style: TextStyle(fontSize: 13.5, color: Palette.text),
                            ),
                            Text(
                              '基础 AC ${jsNum(a['baseAc'])}',
                              style: TextStyle(fontSize: 11.5, color: Palette.textMute),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () {
                          armors.removeAt(i);
                          _refresh();
                        },
                      ),
                    ],
                  );
                }),
              ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('dnd_add_armor'),
              onPressed: _pickArmor,
              icon: const Icon(Icons.shield_outlined, size: 16),
              label: const Text('从 PHB 护甲表添加'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '武器攻击（${weapons.length} 件）',
        subtitle: '系统根据力量/敏捷、灵巧属性与职业熟练自动算好命中与伤害加值',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (weapons.isEmpty)
              Text(
                '尚未添加武器',
                style: TextStyle(fontSize: 12, color: Palette.textMute),
              )
            else
              for (var i = 0; i < weapons.length; i++) ...<Widget>[
                Builder(builder: (_) {
                  final w = asMap(weapons[i]);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Palette.surface2,
                        borderRadius: BorderRadius.circular(Radii.sm),
                        border: Border.all(color: Palette.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${jsStr(w['name'])}  命中 ${jsStr(w['attackBonus'])}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: Palette.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '伤害 ${jsStr(w['damage'])} ${jsStr(w['damageBonus'])} · ${jsStr(w['properties'])}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Palette.textMute,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () {
                              weapons.removeAt(i);
                              _refresh();
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('dnd_add_weapon'),
              onPressed: _pickWeapon,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('从 PHB 武器库添加'),
            ),
          ],
        ),
      ),
      if (isCaster) ...<Widget>[
        const SizedBox(height: 12),
        SectionCard(
          title: '施法与法术书',
          subtitle: cls.casterType == 'half' && lv < 2
              ? '${cls.name}将在 2 级正式解锁施法能力'
              : '法术豁免 DC ${jsNum(der['spellSaveDC'])} · 法术攻击 ${dnd5eSigned(jsNum(der['spellAttackBonus']))}'
                  '${slots.isNotEmpty ? ' · 法术位 ${slots.entries.map((e) => '${e.key}环×${e.value}').join('/')}' : ''}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (dnd5eSpells.any((s) => s.level == 0 && s.classes.contains(cls.id))) ...<Widget>[
                FieldLabel('戏法（0 环）'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final sp in dnd5eSpells.where(
                      (s) => s.level == 0 && s.classes.contains(cls.id),
                    ))
                      FilterChip(
                        label: Text(sp.name),
                        selected: cantrips.contains(sp.id),
                        onSelected: (sel) {
                          final next = List<String>.from(cantrips);
                          if (sel) {
                            if (!next.contains(sp.id)) next.add(sp.id);
                          } else {
                            next.remove(sp.id);
                          }
                          _d['cantrips'] = next;
                          _refresh();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              FieldLabel('法术列表（1-3 环）'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final sp in dnd5eSpells.where(
                    (s) => s.level >= 1 && s.classes.contains(cls.id),
                  ))
                    FilterChip(
                      label: Text('${sp.level}环·${sp.name}'),
                      selected: spells.contains(sp.id),
                      onSelected: (sel) {
                        final next = List<String>.from(spells);
                        if (sel) {
                          if (!next.contains(sp.id)) next.add(sp.id);
                        } else {
                          next.remove(sp.id);
                        }
                        _d['spells'] = next;
                        _refresh();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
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
