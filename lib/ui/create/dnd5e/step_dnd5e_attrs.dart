// ============================================================
// step_dnd5e_attrs.dart — D&D 5e 向导第 4 步：六维属性分配
//
// 支持玩家手册（PHB p.12-13）三种标准方式：
//   1. 标准数列 [15, 14, 13, 12, 10, 8]
//   2. 27 点购点（基础值 8-15，阶梯费用）
//   3. 4d6 取高 3 掷骰（掷出 6 组并展示明细）
// 另提供「按职业推荐一键分配」，帮助不熟悉规则的新手快速上手。
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../../theme.dart';
import '../../widgets.dart';

class StepDnd5eAttrs extends StatefulWidget {
  const StepDnd5eAttrs({
    super.key,
    required this.draft,
    required this.onChanged,
    this.embedded = false,
  });

  final Character draft;
  final VoidCallback onChanged;
  final bool embedded;

  @override
  State<StepDnd5eAttrs> createState() => _StepDnd5eAttrsState();
}

class _StepDnd5eAttrsState extends State<StepDnd5eAttrs> {
  Character get _c => widget.draft;
  Map<String, Object?> get _d => dnd5eData(_c);

  String get _method {
    final m = jsStr(_d['attrMethod']);
    return (m == 'point_buy' || m == 'roll_4d6' || m == 'custom')
        ? m
        : 'standard_array';
  }

  int get _budget => dnd5ePointBuyBudgetOf(_c);
  int get _cap => dnd5eAttrCapOf(_c);

  Map<String, Object?> get _base {
    final raw = _d['baseAttributes'];
    if (raw is Map<String, Object?>) return raw;
    final m = <String, Object?>{
      'str': 15,
      'dex': 14,
      'con': 13,
      'int': 12,
      'wis': 10,
      'cha': 8,
    };
    _d['baseAttributes'] = m;
    return m;
  }

  void _setMethod(String m) {
    if (_method == 'roll_4d6') {
      _d['rolledAssign'] = Map<String, Object?>.of(_base);
    }
    _d['attrMethod'] = m;
    if (m == 'standard_array') {
      _applyPoolRecommended(dnd5eStandardArray);
    } else if (m == 'point_buy') {
      for (final k in dnd5eAbilityKeys) {
        final v = (jsParseInt(_base[k]) ?? 10).clamp(8, _cap);
        _base[k] = v;
      }
      // 若超出 27 点，回退到标准数列（总价刚好 27 点）
      final spent = dnd5ePointBuySpent(_base);
      if (spent == null || spent > _budget) {
        _applyPoolRecommended(dnd5eStandardArray);
      }
    } else if (m == 'roll_4d6') {
      final groups = asList(_d['rolledGroups']);
      if (groups.length != 6) {
        _roll4d6();
        return;
      }
      final prior = asMap(_d['rolledAssign']);
      final pool = groups.map((g) => jsNum(asMap(g)['total'])).toList();
      final old = dnd5eAbilityKeys.map((k) => jsNum(prior[k])).toList();
      if ((old..sort()).join(',') == (pool..sort()).join(',')) {
        _base.addAll(prior);
      } else {
        _applyPoolRecommended(pool);
        return;
      }
    }
    recalcDnd5e(_c);
    widget.onChanged();
  }

  void _applyPoolRecommended(List<int> pool) {
    final cls = dnd5eClassById(jsStr(_d['classId']));
    final order = cls?.recommendedOrder ?? dnd5eAbilityKeys;
    final sorted = List<int>.from(pool)..sort((a, b) => b.compareTo(a));
    for (var i = 0; i < order.length; i++) {
      _base[order[i]] = sorted[i];
    }
    recalcDnd5e(_c);
    widget.onChanged();
  }

  void _roll4d6() {
    final groups = dnd5eRoll4d6DropLowest();
    _d['rolledGroups'] = groups.map((g) => g.toMap()).toList();
    HapticFeedback.lightImpact();
    _applyPoolRecommended(groups.map((g) => g.total).toList());
  }

  void _swapScore(String key, int newVal) {
    final oldVal = jsParseInt(_base[key]) ?? 10;
    if (oldVal == newVal) return;
    // 在标准数列/掷骰分配下，把原来持有 newVal 的另一个属性与它交换，保证总数不丢不重
    for (final other in dnd5eAbilityKeys) {
      if (other != key && (jsParseInt(_base[other]) ?? 0) == newVal) {
        _base[other] = oldVal;
        break;
      }
    }
    _base[key] = newVal;
    recalcDnd5e(_c);
    widget.onChanged();
  }

  void _bumpPointBuy(String key, int delta) {
    final cur = (jsParseInt(_base[key]) ?? 8).clamp(8, _cap);
    final next = (cur + delta).clamp(8, _cap);
    if (next == cur) return;
    final testMap = Map<String, Object?>.from(_base)..[key] = next;
    final spent = dnd5ePointBuySpent(testMap);
    if (spent == null || spent > _budget) return;
    _base[key] = next;
    recalcDnd5e(_c);
    widget.onChanged();
  }

  void _setAttrCap(int cap) {
    _d['attrCap'] = cap;
    if (_method == 'point_buy') {
      for (final k in dnd5eAbilityKeys) {
        final v = jsParseInt(_base[k]) ?? 8;
        if (v > cap) _base[k] = cap;
      }
      final spent = dnd5ePointBuySpent(_base);
      if (spent == null || spent > _budget) {
        _applyPoolRecommended(dnd5eStandardArray);
      }
    }
    recalcDnd5e(_c);
    widget.onChanged();
  }

  void _setCustomAttr(String key, int value) {
    if ((jsParseInt(_base[key]) ?? 10) == value) return;
    setState(() {
      _base[key] = value;
      recalcDnd5e(_c);
    });
    widget.onChanged();
  }

  void _asi(String k, int delta) {
    _d['manualAsi'] = true;
    final a = asMap(_d['asiBonuses']);
    _d['asiBonuses'] = {...a, k: jsNum(a[k]) + delta};
    recalcDnd5e(_c);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final cls = dnd5eClassById(jsStr(_d['classId']));
    final racial = dnd5eRacialBonuses(_c);
    final der = _c.derivedStats;
    final spent = dnd5ePointBuySpent(_base);
    final rolledGroups = asList(_d['rolledGroups']).map(asMap).toList();
    final pool = _method == 'roll_4d6' && rolledGroups.length == 6
        ? rolledGroups.map((g) => jsNum(g['total'])).toList()
        : dnd5eStandardArray;

    final children = <Widget>[
      SectionCard(
        title: '属性生成方式',
        subtitle: '推荐新手使用「标准数列」或「27 点购点」；喜欢随机乐趣可选「4d6 取高 3」',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(
                  value: 'standard_array',
                  label: Text('标准数列'),
                ),
                ButtonSegment<String>(value: 'point_buy', label: Text('27点购点')),
                ButtonSegment<String>(value: 'roll_4d6', label: Text('4d6取高3')),
                ButtonSegment<String>(value: 'custom', label: Text('自定义')),
              ],
              selected: <String>{_method},
              showSelectedIcon: false,
              onSelectionChanged: (v) => _setMethod(v.first),
            ),
            if (_method != 'custom') ...<Widget>[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '属性上限（可分配的最高单项数值）',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                  DropdownButton<int>(
                    key: const Key('dnd_attr_cap'),
                    value: _cap,
                    isDense: true,
                    items: <DropdownMenuItem<int>>[
                      for (final cap in dnd5eAttrCapOptions)
                        DropdownMenuItem<int>(value: cap, child: Text('$cap')),
                    ],
                    onChanged: (v) {
                      if (v != null) _setAttrCap(v);
                    },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            if (_method == 'standard_array') ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '可用数值：15 / 14 / 13 / 12 / 10 / 8（互换分配）',
                      style: TextStyle(fontSize: 12, color: Palette.textDim),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('dnd_attr_recommend'),
                    onPressed: () => _applyPoolRecommended(dnd5eStandardArray),
                    icon: const Icon(Icons.auto_fix_high, size: 15),
                    label: Text(
                      cls != null ? '按${cls.name}推荐' : '推荐分配',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ] else if (_method == 'point_buy') ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '预算：已用 ${spent ?? 0} / $_budget 点'
                      '（剩余 ${_budget - (spent ?? 0)} 点）',
                      key: const Key('dnd_point_buy_status'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: (spent != null && spent <= _budget)
                            ? Palette.goldStr
                            : Palette.danger,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      for (final k in dnd5eAbilityKeys) {
                        _base[k] = 8;
                      }
                      recalcDnd5e(_c);
                      widget.onChanged();
                    },
                    child: const Text('全重置为 8', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ] else if (_method == 'roll_4d6') ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      key: const Key('dnd_roll_4d6'),
                      onPressed: _roll4d6,
                      icon: const Icon(Icons.casino_outlined, size: 16),
                      label: const Text('掷出 6 组属性 (4d6取高3)'),
                    ),
                  ),
                ],
              ),
              if (rolledGroups.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final g in rolledGroups)
                      Pill(
                        text: '${g['total']} (${asList(g['dice']).join(',')})',
                        color: Palette.goldStr,
                      ),
                  ],
                ),
              ],
            ] else ...<Widget>[
              Text(
                '自定义：六维属性可自由填写，不受范围与购点限制。',
                style: TextStyle(fontSize: 12.5, color: Palette.textDim),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '六维属性总览',
        subtitle: '最终值包含种族、等级提升与已解锁的职业修正',
        child: Column(
          children: <Widget>[
            if (dndAttributeError(_c) != null)
              Text(
                dndAttributeError(_c)!,
                style: TextStyle(color: Palette.danger),
              ),
            if (dndAsiBudget(_c) > 0) ...[
              Text(
                '属性提升 · 已分配 ${asMap(_d['asiBonuses']).values.fold<int>(0, (a, v) => a + jsNum(v))} / ${dndAsiBudget(_c)}',
              ),
              Wrap(
                children: [
                  for (final k in dnd5eAbilityKeys)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '减少提升',
                          onPressed: jsNum(asMap(_d['asiBonuses'])[k]) > 0
                              ? () => _asi(k, -1)
                              : null,
                          icon: const Icon(Icons.remove),
                        ),
                        Text(
                          '${dnd5eAbilityName(k)} +${asMap(_d['asiBonuses'])[k]}',
                        ),
                        IconButton(
                          tooltip: '分配提升',
                          onPressed:
                              jsNum(_c.attributes[k]) < 20 &&
                                  asMap(_d['asiBonuses']).values.fold<int>(
                                        0,
                                        (a, v) => a + jsNum(v),
                                      ) <
                                      dndAsiBudget(_c)
                              ? () => _asi(k, 1)
                              : null,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                ],
              ),
              TextButton(
                onPressed: () {
                  _d['manualAsi'] = false;
                  _d['autoAsi'] = true;
                  _d['asiBonuses'] = <String, int>{};
                  recalcDnd5e(_c);
                  widget.onChanged();
                },
                child: const Text('按职业重新推荐提升'),
              ),
            ],
            for (final k in dnd5eAbilityKeys) ...<Widget>[
              _AbilityRow(
                abilityKey: k,
                baseVal: jsParseInt(_base[k]) ?? 10,
                racialBonus: racial[k] ?? 0,
                finalVal: jsNum(_c.attributes[k]),
                method: _method,
                pool: pool,
                pointBuySpent: spent ?? 0,
                attrCap: _cap,
                pointBuyBudget: _budget,
                isPrimary: cls?.primaryAbilities.contains(k) ?? false,
                onSwapPool: (v) => _swapScore(k, v),
                onBumpPointBuy: (delta) => _bumpPointBuy(k, delta),
                onSetCustom: (v) => _setCustomAttr(k, v),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '实时派生战斗预览',
        child: Row(
          children: <Widget>[
            Expanded(
              child: StatTile(
                label: '生命上限 HP',
                value: '${jsNum(der['maxHP'])}',
                color: Palette.danger,
                compact: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatTile(
                label: '护甲等级 AC',
                value: '${jsNum(der['ac'])}',
                color: Palette.gold,
                compact: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatTile(
                label: '先攻',
                value: dnd5eSigned(jsNum(der['initiative'])),
                color: Palette.teal,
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

class _AbilityRow extends StatelessWidget {
  const _AbilityRow({
    required this.abilityKey,
    required this.baseVal,
    required this.racialBonus,
    required this.finalVal,
    required this.method,
    required this.pool,
    required this.pointBuySpent,
    required this.attrCap,
    required this.pointBuyBudget,
    required this.isPrimary,
    required this.onSwapPool,
    required this.onBumpPointBuy,
    this.onSetCustom,
  });

  final String abilityKey;
  final int baseVal;
  final int racialBonus;
  final int finalVal;
  final String method;
  final List<int> pool;
  final int pointBuySpent;
  final int attrCap;
  final int pointBuyBudget;
  final bool isPrimary;
  final void Function(int val) onSwapPool;
  final void Function(int delta) onBumpPointBuy;
  final void Function(int val)? onSetCustom;

  @override
  Widget build(BuildContext context) {
    final mod = dnd5eModifier(finalVal);
    final uniquePool = pool.toSet().toList()..sort((a, b) => b.compareTo(a));
    if (!uniquePool.contains(baseVal)) uniquePool.add(baseVal);

    final nextCost = dnd5ePointBuyCost[baseVal + 1];
    final curCost = dnd5ePointBuyCost[baseVal] ?? 0;
    final canInc =
        baseVal < attrCap &&
        nextCost != null &&
        (pointBuySpent - curCost + nextCost) <= pointBuyBudget;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.surface2,
        borderRadius: BorderRadius.circular(Radii.sm),
        border: Border.all(
          color: isPrimary
              ? Palette.gold.withValues(alpha: 0.45)
              : Palette.border,
        ),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 78,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      dnd5eAbilityName(abilityKey),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isPrimary ? Palette.goldStr : Palette.text,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dnd5eAbilityAbbr(abilityKey),
                      style: TextStyle(fontSize: 10, color: Palette.textMute),
                    ),
                  ],
                ),
                if (isPrimary)
                  Text(
                    '职业主属性',
                    style: TextStyle(fontSize: 10, color: Palette.gold),
                  ),
              ],
            ),
          ),
          if (method == 'custom') ...<Widget>[
            SizedBox(
              width: 52,
              child: TextFormField(
                key: Key('dnd_custom_attr_$abilityKey'),
                initialValue: '$baseVal',
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => onSetCustom?.call(jsParseInt(v) ?? 10),
              ),
            ),
          ] else if (method == 'point_buy') ...<Widget>[
            IconButton(
              key: Key('dnd_pb_dec_$abilityKey'),
              onPressed: baseVal > 8 ? () => onBumpPointBuy(-1) : null,
              icon: const Icon(Icons.remove_circle_outline, size: 18),
              visualDensity: VisualDensity.compact,
            ),
            SizedBox(
              width: 28,
              child: Text(
                '$baseVal',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Palette.text,
                ),
              ),
            ),
            IconButton(
              key: Key('dnd_pb_inc_$abilityKey'),
              onPressed: canInc ? () => onBumpPointBuy(1) : null,
              icon: const Icon(Icons.add_circle_outline, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ] else ...<Widget>[
            DropdownButton<int>(
              key: Key('dnd_pool_pick_$abilityKey'),
              value: baseVal,
              underline: const SizedBox.shrink(),
              isDense: true,
              items: <DropdownMenuItem<int>>[
                for (final v in uniquePool)
                  DropdownMenuItem<int>(
                    value: v,
                    child: Text('$v', style: const TextStyle(fontSize: 14)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) onSwapPool(v);
              },
            ),
          ],
          const Spacer(),
          if (racialBonus != 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                '+$racialBonus种族',
                style: TextStyle(fontSize: 11, color: Palette.teal),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Palette.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Palette.border),
            ),
            child: Text(
              '$finalVal (${dnd5eSigned(mod)})',
              key: Key('dnd_attr_final_$abilityKey'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Palette.goldStr,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
