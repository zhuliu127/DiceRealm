// ============================================================
// step_dnd5e_gear.dart — D&D 5e 向导第 7 步：随身行囊与币制
//
// 支持 embedded: true 内嵌到已保存角色卡编辑页。
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/character.dart';
import '../../../domain/dnd5e/dnd5e_data.dart';
import '../../../domain/dnd5e/dnd5e_rules.dart';
import '../../../domain/js_compat.dart';
import '../../widgets.dart';
import '../../notice.dart';

class StepDnd5eGear extends StatefulWidget {
  const StepDnd5eGear({
    super.key,
    required this.draft,
    required this.onChanged,
    this.embedded = false,
  });

  final Character draft;
  final VoidCallback onChanged;
  final bool embedded;

  @override
  State<StepDnd5eGear> createState() => _StepDnd5eGearState();
}

class _StepDnd5eGearState extends State<StepDnd5eGear> {
  Character get _c => widget.draft;
  Map<String, Object?> get _d => dnd5eData(_c);
  List<Object?> get _items => asList(_c.raw['items']);

  final List<int> _rowIds = <int>[];
  int _nextId = 0;

  List<int> _ensureRowIds() {
    if (_rowIds.length != _items.length) {
      _rowIds
        ..clear()
        ..addAll(List<int>.generate(_items.length, (_) => _nextId++));
    }
    return _rowIds;
  }

  Map<String, Object?> get _currency {
    final raw = _d['currency'];
    if (raw is Map<String, Object?>) return raw;
    final m = <String, Object?>{'cp': 0, 'sp': 0, 'ep': 0, 'gp': 0, 'pp': 0};
    _d['currency'] = m;
    return m;
  }

  void _addPack(Dnd5ePackDef pack) {
    for (final it in pack.items) {
      _items.add(<String, Object?>{
        'name': it,
        'quantity': 1,
        'description': pack.name,
      });
      _rowIds.add(_nextId++);
    }
    setState(() {});
    widget.onChanged();
    ScaffoldMessenger.of(context).showSlot(
      SnackBar(content: Text('已添加「${pack.name}」（共 ${pack.items.length} 项）')),
    );
  }

  void _addItem(String name) {
    _items.add(<String, Object?>{
      'name': name,
      'quantity': 1,
      'description': '',
    });
    _rowIds.add(_nextId++);
    setState(() {});
    widget.onChanged();
    if (name.isNotEmpty) {
      ScaffoldMessenger.of(context).showSlot(
        SnackBar(content: Text('已添加 $name')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = _currency;
    _ensureRowIds();

    final children = <Widget>[
      SectionCard(
        title: '钱币与财富（D&D 五币制）',
        subtitle: '1 白金币(PP) = 10 金币(GP) = 20 银金币(EP) = 100 银币(SP) = 1000 铜币(CP)',
        child: Row(
          children: <Widget>[
            for (final coin in const <List<String>>[
              <String>['pp', '白金 PP'],
              <String>['gp', '金币 GP'],
              <String>['ep', '银金 EP'],
              <String>['sp', '银币 SP'],
              <String>['cp', '铜币 CP'],
            ]) ...<Widget>[
              if (coin[0] != 'pp') const SizedBox(width: 6),
              Expanded(
                child: TextFormField(
                  key: Key('dnd_coin_${coin[0]}'),
                  initialValue: '${jsNum(cur[coin[0]])}',
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText: coin[1],
                    isDense: true,
                  ),
                  onChanged: (v) {
                    cur[coin[0]] = int.tryParse(v.trim()) ?? 0;
                    widget.onChanged();
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '冒险套组一键添加',
        subtitle: '按 PHB 标准探索包直接装进背包',
        child: Wrap(
          spacing: 7,
          runSpacing: 7,
          children: <Widget>[
            for (final pack in dnd5ePacks)
              ActionChip(
                key: Key('dnd_pack_${pack.name}'),
                label: Text('＋ ${pack.name}'),
                onPressed: () => _addPack(pack),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '常用冒险道具快捷添加',
        child: Wrap(
          spacing: 7,
          runSpacing: 7,
          children: <Widget>[
            for (var i = 0; i < dnd5eQuickGear.length; i++)
              InkWell(
                key: Key('dnd_quick_gear_$i'),
                borderRadius: BorderRadius.circular(20),
                onTap: () => _addItem(dnd5eQuickGear[i]),
                child: Pill(text: '＋ ${dnd5eQuickGear[i]}'),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: '背包清单',
        subtitle: '共 ${_items.length} 项',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_items.isEmpty)
              EmptyState(
                emoji: '🎒',
                icon: Icons.backpack_outlined,
                title: '行囊还是空的',
                hint: '点击上方冒险套组或下方添加物品',
              )
            else
              for (var i = 0; i < _items.length; i++) _itemRow(i),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('dnd_btn_add_item'),
              onPressed: () => _addItem(''),
              child: const Text('＋ 添加自定义物品'),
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

  Widget _itemRow(int i) {
    final it = asMap(_items[i]);
    final tag = '${_rowIds[i]}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextFormField(
              key: Key('dnd_item_name_$tag'),
              initialValue: jsStr(it['name']),
              decoration: const InputDecoration(hintText: '物品名称', isDense: true),
              onChanged: (v) {
                it['name'] = v;
                widget.onChanged();
              },
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 72,
            child: TextFormField(
              key: Key('dnd_item_qty_$tag'),
              initialValue:
                  '${jsNum(it['quantity']) == 0 ? 1 : jsNum(it['quantity'])}',
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(labelText: '数量', isDense: true),
              onChanged: (v) {
                it['quantity'] = int.tryParse(v.trim()) ?? 1;
                widget.onChanged();
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18),
            onPressed: () {
              _items.removeAt(i);
              _rowIds.removeAt(i);
              setState(() {});
              widget.onChanged();
            },
          ),
        ],
      ),
    );
  }
}
