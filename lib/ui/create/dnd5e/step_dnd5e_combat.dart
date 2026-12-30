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

  Future<void> _applyStarter() async {
    final existing =
        [
          'weapons',
          'armors',
          'items',
        ].any((k) => asList(_c.raw[k]).isNotEmpty) ||
        [
          'spells',
          'cantrips',
          'spellbook',
        ].any((k) => asList(_d[k]).isNotEmpty) ||
        asMap(_d['currency']).values.any((v) => jsNum(v) != 0) ||
        jsTruthy(_d['shieldEquipped']);
    if (existing) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('替换现有装备与法术？'),
          content: const Text('将重新配置武器、护甲、盾牌、背包、钱币、戏法与法术。法师的法术书也会重建。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('确认替换'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    applyDnd5eStarterKit(_c);
    if (mounted) setState(() {});
    widget.onChanged();
    ScaffoldMessenger.of(context)
        .showSlot(const SnackBar(content: Text('已一键配置职业+背景初始武器、护甲、背包与推荐法术')));
  }

  Future<void> _pickWeapon() async {
    final allowed = dnd5eWeapons
        .where((w) => dnd5eIsWeaponProficient(_c, w))
        .toList();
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
                'PHB 武器库（${allowed.length} 件，仅显示有职业熟练项的）',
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
                itemCount: allowed.length,
                itemBuilder: (_, i) {
                  final w = allowed[i];
                  return ListTile(
                    title: Text('${w.name}（${w.category}）'),
                    subtitle: Text('${w.damage} · ${w.properties}'),
                    trailing: Text(
                      w.cost,
                      style: TextStyle(color: Palette.gold),
                    ),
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
    final allowed = dnd5eArmors
        .where((a) => dnd5eIsArmorCategoryProficient(_c, a.category))
        .toList();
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
                'PHB 护甲表（${allowed.length} 种，仅显示有职业熟练项的）',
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
                itemCount: allowed.length,
                itemBuilder: (_, i) {
                  final a = allowed[i];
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
                    trailing: Text(
                      a.cost,
                      style: TextStyle(color: Palette.gold),
                    ),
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

  Future<void> _addCustomWeapon() async {
    final nameCtrl = TextEditingController();
    final damageCtrl = TextEditingController(text: '1d8 挥砍');
    final propCtrl = TextEditingController();
    var category = '军用近战';
    var finesse = false;
    var ranged = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('自由设计武器'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '武器名称'),
                ),
                TextField(
                  controller: damageCtrl,
                  decoration: const InputDecoration(labelText: '伤害（如 1d8 挥砍）'),
                ),
                DropdownButton<String>(
                  value: category,
                  items: <DropdownMenuItem<String>>[
                    for (final c in <String>['简易近战', '简易远程', '军用近战', '军用远程'])
                      DropdownMenuItem<String>(value: c, child: Text(c)),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => category = v ?? category),
                ),
                CheckboxListTile(
                  value: finesse,
                  onChanged: (v) => setDialogState(() => finesse = v ?? false),
                  title: const Text('灵巧'),
                  dense: true,
                ),
                CheckboxListTile(
                  value: ranged,
                  onChanged: (v) => setDialogState(() => ranged = v ?? false),
                  title: const Text('远程'),
                  dense: true,
                ),
                TextField(
                  controller: propCtrl,
                  decoration: const InputDecoration(labelText: '属性（可选）'),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    asList(_c.raw['weapons']).add(<String, Object?>{
      'name': nameCtrl.text.trim(),
      'category': category,
      'damage': damageCtrl.text.trim(),
      'properties': propCtrl.text.trim(),
      'finesse': finesse,
      'ranged': ranged,
    });
    _refresh();
  }

  Future<void> _addCustomArmor() async {
    final nameCtrl = TextEditingController();
    final baseAcCtrl = TextEditingController(text: '14');
    final maxDexCtrl = TextEditingController(text: '0');
    final strReqCtrl = TextEditingController(text: '0');
    var category = '中甲';
    var stealth = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('自由设计护甲'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '护甲名称'),
                ),
                DropdownButton<String>(
                  value: category,
                  items: <DropdownMenuItem<String>>[
                    for (final c in <String>['轻甲', '中甲', '重甲'])
                      DropdownMenuItem<String>(value: c, child: Text(c)),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => category = v ?? category),
                ),
                TextField(
                  controller: baseAcCtrl,
                  decoration: const InputDecoration(labelText: '基础 AC'),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: maxDexCtrl,
                  decoration: const InputDecoration(
                    labelText: '敏捷上限（-1 无上限，0 不加）',
                  ),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: strReqCtrl,
                  decoration: const InputDecoration(labelText: '力量需求'),
                  keyboardType: TextInputType.number,
                ),
                CheckboxListTile(
                  value: stealth,
                  onChanged: (v) => setDialogState(() => stealth = v ?? false),
                  title: const Text('隐匿劣势'),
                  dense: true,
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    final armors = asList(_c.raw['armors']);
    for (final raw in armors) {
      asMap(raw)['equipped'] = false;
    }
    armors.add(<String, Object?>{
      'name': nameCtrl.text.trim(),
      'category': category,
      'baseAc': int.tryParse(baseAcCtrl.text.trim()) ?? 14,
      'maxDex': int.tryParse(maxDexCtrl.text.trim()) ?? 0,
      'strReq': int.tryParse(strReqCtrl.text.trim()) ?? 0,
      'stealthDisadv': stealth,
      'equipped': true,
    });
    _refresh();
  }

  void _showSpellDetail(Dnd5eSpellDef sp) {
    final levelText = sp.level == 0 ? '戏法' : '${sp.level}环法术';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${sp.name}（$levelText·${sp.school}）'),
        content: SingleChildScrollView(
          child: Text(
            sp.desc,
            style: const TextStyle(fontSize: 14, height: 1.6),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _spellInfoButton(Dnd5eSpellDef sp) {
    return IconButton(
      key: Key('dnd_spell_info_${sp.id}'),
      tooltip: '查看法术说明',
      icon: const Text(
        '？',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      onPressed: () => _showSpellDetail(sp),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cls = dnd5eClassById(jsStr(_d['classId']));
    final der = _c.derivedStats;
    final weapons = asList(_c.raw['weapons']);
    final armors = asList(_c.raw['armors']);
    final shield = jsTruthy(_d['shieldEquipped']);
    final shieldProf = dnd5eIsShieldProficient(_c);
    final isCaster =
        cls != null &&
        (cls.spellcastingAbility.isNotEmpty || dndThirdCaster(_c));
    final spellClass = dndSpellClass(_c);
    final cantrips = asList(_d['cantrips']).map(jsStr).toList();
    final spells = asList(_d['spells']).map(jsStr).toList();
    final lv = dnd5eLevelOf(_c);
    final slots = asMap(der['spellSlots']);
    final maxSpellLevel = dnd5eMaxSpellLevel(_c);
    final cantripLimit = dnd5eCantripLimit(_c);
    final spellLimit = dnd5eSpellLimit(_c);
    final book = asList(_d['spellbook'] ?? _d['spells']).map(jsStr).toSet();
    final warning = dndLoadoutError(_c);
    final spellCounts = dnd5eSpellCountsByLevel(_c);

    final children = <Widget>[
      if (warning != null)
        SectionCard(
          title: '需要调整',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(warning),
              if (!dnd5eSpellSelectionValid(_c)) ...[
                const Text('点 × 可移除不再适用的选择'),
                Wrap(
                  children: [
                    for (final field in [
                      'cantrips',
                      'spells',
                      if (cls?.id == 'wizard') 'spellbook',
                    ])
                      for (final id in asList(_d[field]).map(jsStr))
                        InputChip(
                          label: Text(
                            '${field == 'spellbook' ? '书中 · ' : ''}${dnd5eSpellById(id)?.name ?? id}',
                          ),
                          onDeleted: () {
                            _d[field] = asList(_d[field])
                                .where((x) => x != id)
                                .toList();
                            if (field == 'spellbook') {
                              _d['spells'] = spells
                                  .where((x) => x != id)
                                  .toList();
                            }
                            _refresh();
                          },
                        ),
                  ],
                ),
              ],
            ],
          ),
        ),
      if (cls?.id == 'druid') const Text('德鲁伊应使用非金属护甲和盾牌'),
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
        subtitle:
            '先攻 ${dnd5eSigned(jsNum(der['initiative']))} · 生命上限 ${jsNum(der['maxHP'])} · 速度 ${jsNum(der['speed'])} 尺',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    shieldProf ? '持盾（盾牌 AC +2）' : '持盾（盾牌 AC +2）· 当前职业无盾牌熟练项',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                Switch(
                  value: shield,
                  onChanged: shieldProf || shield
                      ? (v) {
                          _d['shieldEquipped'] = v;
                          _refresh();
                        }
                      : null,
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
                Builder(
                  builder: (_) {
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
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: Palette.text,
                                ),
                              ),
                              Text(
                                '基础 AC ${jsNum(a['baseAc'])}',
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
                            armors.removeAt(i);
                            _refresh();
                          },
                        ),
                      ],
                    );
                  },
                ),
              ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('dnd_add_armor'),
              onPressed: _pickArmor,
              icon: const Icon(Icons.shield_outlined, size: 16),
              label: const Text('从 PHB 护甲表添加'),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('dnd_custom_armor'),
              onPressed: _addCustomArmor,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('自由设计护甲'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '护甲 / 武器熟练项自定义',
        subtitle: '升级或冒险后新学会的熟练项可在此自由开关；关闭后对应类别的护甲/武器不会出现在选择列表',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            FieldLabel('护甲与盾牌熟练项'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final cat in <String>['轻甲', '中甲', '重甲', '盾牌'])
                  FilterChip(
                    showCheckmark: false,
                    label: Text(cat),
                    selected: dnd5eIsArmorCategoryProficient(_c, cat),
                    onSelected: (v) {
                      asMap(_d['armorProfOverrides'])[cat] = v;
                      _refresh();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            FieldLabel('武器熟练项'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final cat in <String>['简易武器', '军用武器'])
                  FilterChip(
                    showCheckmark: false,
                    label: Text(cat),
                    selected: dnd5eIsWeaponCategoryProficient(_c, cat),
                    onSelected: (v) {
                      asMap(_d['weaponProfOverrides'])[cat] = v;
                      _refresh();
                    },
                  ),
              ],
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
                Builder(
                  builder: (_) {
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
                                  if (w['proficient'] == false)
                                    const Text('未熟练 · 攻击不加熟练加值'),
                                  if (w['finesse'] == true ||
                                      dnd5eWeaponByName(jsStr(w['name']))
                                              ?.finesse ==
                                          true)
                                    DropdownButton<String>(
                                      isExpanded: true,
                                      value:
                                          const [
                                            'str',
                                            'dex',
                                          ].contains(w['attackAbility'])
                                          ? jsStr(w['attackAbility'])
                                          : 'auto',
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'auto',
                                          child: Text('灵巧 · 取较高值'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'str',
                                          child: Text('力量'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'dex',
                                          child: Text('敏捷'),
                                        ),
                                      ],
                                      onChanged: (v) {
                                        w['attackAbility'] = v;
                                        _refresh();
                                      },
                                    ),
                                  if (jsStr(_d['fightingStyle'])
                                          .startsWith('决斗') &&
                                      !jsTruthy(w['ranged']) &&
                                      !jsStr(w['properties']).contains('双手'))
                                    DropdownButton<String>(
                                      isExpanded: true,
                                      value:
                                          const [
                                            'two',
                                            'dual',
                                          ].contains(w['grip'])
                                          ? jsStr(w['grip'])
                                          : 'one',
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'one',
                                          child: Text('单手 · 另一手无武器'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'dual',
                                          child: Text('另一手持武器'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'two',
                                          child: Text('双手握持'),
                                        ),
                                      ],
                                      onChanged: (v) {
                                        w['grip'] = v;
                                        _refresh();
                                      },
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
                  },
                ),
              ],
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('dnd_add_weapon'),
              onPressed: _pickWeapon,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('从 PHB 武器库添加'),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              key: const Key('dnd_custom_weapon'),
              onPressed: _addCustomWeapon,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('自由设计武器'),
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
              if (maxSpellLevel == 0)
                Text(
                  '当前等级尚未解锁法术位，升级后才能选择法术。',
                  style: TextStyle(fontSize: 12.5, color: Palette.textMute),
                ),
              if (maxSpellLevel == 0) const SizedBox(height: 8),
              if (dnd5eSpells.any(
                (s) => s.level == 0 && s.classes.contains(spellClass),
              )) ...<Widget>[
                FieldLabel('戏法（0 环）· 已选 ${cantrips.length} / $cantripLimit'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final sp in dnd5eSpells.where(
                      (s) => s.level == 0 && s.classes.contains(spellClass),
                    ))
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          FilterChip(
                            showCheckmark: false,
                            label: Text(sp.name),
                            selected: cantrips.contains(sp.id),
                            onSelected: (sel) {
                              final next = List<String>.from(cantrips);
                              if (sel) {
                                if (next.contains(sp.id) ||
                                    next.length >= cantripLimit) {
                                  return;
                                }
                                next.add(sp.id);
                              } else {
                                next.remove(sp.id);
                              }
                              _d['cantrips'] = next;
                              _refresh();
                            },
                          ),
                          _spellInfoButton(sp),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (maxSpellLevel > 0) ...<Widget>[
                if (dndThirdCaster(_c))
                  Text(
                    dndActiveSubclass(_c) == 'arcane_trickster'
                        ? '诡术师以惑控和幻术为主，戏法须包含法师之手。3、8、14、20 级各有一个跨学派名额。'
                        : '奥法骑士以防护和塑能为主，3、8、14、20 级各有一个跨学派名额。',
                  ),
                if (cls.id == 'wizard') ...[
                  FieldLabel('法术书 · 已收录 ${book.length} 项'),
                  const Text('可记录额外抄录的法术。下方准备法术时会自动收录。'),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final sp in dnd5eSpells.where(
                        (s) =>
                            s.level > 0 &&
                            s.level <= maxSpellLevel &&
                            s.classes.contains('wizard'),
                      ))
                        FilterChip(
                          label: Text(sp.name),
                          selected: book.contains(sp.id),
                          onSelected: spells.contains(sp.id)
                              ? null
                              : (v) {
                                  if (v) {
                                    book.add(sp.id);
                                  } else {
                                    book.remove(sp.id);
                                  }
                                  _d['spellbook'] = book.toList();
                                  _refresh();
                                },
                        ),
                    ],
                  ),
                ],
                FieldLabel(
                  '${const {'wizard', 'cleric', 'druid', 'paladin'}.contains(cls.id) ? '准备' : '已知'}法术（1–$maxSpellLevel 环）· ${spells.length} / $spellLimit',
                ),
                for (var sl = 1; sl <= maxSpellLevel; sl++)
                  if (dnd5eSpells.any(
                    (s) => s.level == sl && s.classes.contains(spellClass),
                  )) ...<Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Text(
                        '$sl环法术（已选 ${spellCounts[sl] ?? 0}）',
                        key: Key('dnd_spell_level_$sl'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Palette.text,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final sp in dnd5eSpells.where(
                          (s) =>
                              s.level == sl && s.classes.contains(spellClass),
                        ))
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              FilterChip(
                                showCheckmark: false,
                                label: Text('${sp.level}环·${sp.name}'),
                                selected: spells.contains(sp.id),
                                onSelected: (sel) {
                                  final next = List<String>.from(spells);
                                  if (sel) {
                                    if (next.contains(sp.id)) return;
                                    if (next.length >= spellLimit) return;
                                    next.add(sp.id);
                                  } else {
                                    next.remove(sp.id);
                                  }
                                  if (cls.id == 'wizard') {
                                    _d['spellbook'] = {
                                      ...book,
                                      ...next,
                                    }.toList();
                                  }
                                  _d['spells'] = next;
                                  _refresh();
                                },
                              ),
                              _spellInfoButton(sp),
                            ],
                          ),
                      ],
                    ),
                  ],
              ],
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
