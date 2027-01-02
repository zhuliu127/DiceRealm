part of 'table.dart';

extension _PrepActions on _TableState {
  Future<void> openPrep(BuildContext ctx) async {
    if (!dm || !controller.canImportPrep) return;
    final ctl = controller;
    final changed = await showDialog<bool>(
      context: ctx,
      useSafeArea: false,
      barrierDismissible: false,
      builder: (_) => _PrepLibrary(ctl),
    );
    if (!mounted || changed != true) return;
    showPage(phase == 'exploration' ? 3 : 0);
    final saved = await ctl.saveNow();
    tip(saved ? '单位已部署，主持档已保存' : '单位已部署，存档写入失败，请重新保存');
  }
}

String _statLine(Data unit) {
  final stat = asMap(unit['stats']);
  return 'AC ${stat['ac']}   HP ${unit['hp']}/${unit['maxHp']}${jsNum(unit["tempHp"]) > 0 ? " +${unit['tempHp']}" : ""}   先攻 ${signed(stat['initiative'])}   速度 ${stat['speed']} 尺';
}

String _traits(Data unit) => [
  if (roomText(unit['cr']).isNotEmpty) 'CR ${unit['cr']}',
  for (final kv in const {
    'resist': '抗性',
    'immune': '免疫',
    'vulnerable': '易伤',
    'saves': '豁免',
    'skillsText': '技能',
    'features': '特性',
    'manualAttacks': '需手动裁定',
  }.entries)
    if (roomText(unit[kv.key]).isNotEmpty) '${kv.value}  ${unit[kv.key]}',
  for (final w in asList(unit['weapons']).map(asMap))
    '${w['name']}  ${signed(w['attackBonus'])} 命中 · ${w['damage']} · ${w['ranged'] == true ? "远程" : "近战"}',
  if (asList(unit['weapons']).isEmpty) '无可自动结算的攻击，可用自定义动作和 DM 裁定。',
].join('\n');

class _PrepLibrary extends StatefulWidget {
  const _PrepLibrary(this.ctl);
  final RoomController ctl;
  @override
  State<_PrepLibrary> createState() => _PrepLibraryState();
}

class _PrepLibraryState extends State<_PrepLibrary> {
  int tab = 0;
  final search = TextEditingController();
  RoomSession get session => widget.ctl.session;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    await showPrepImport(context, widget.ctl);
    if (!mounted) return;
    final read = session.hostRead;
    search.clear();
    setState(
      () => tab = read?.localEncounters.isNotEmpty == true
          ? 0
          : read?.localActors.any((a) => a['kind'] == 'npc') == true
          ? 1
          : read?.localActors.isNotEmpty == true
          ? 2
          : 3,
    );
  }

  Future<void> deploy(Data selection, List<Data> units) async {
    final result = await showDialog<bool>(
      context: context,
      useSafeArea: false,
      barrierDismissible: false,
      builder: (_) => _DeployForm(session, selection, units),
    );
    if (mounted && result == true) Navigator.pop(context, true);
  }

  Future<void> picture(Data asset) async {
    final before = jsNum(asMap(session.state['scene'])['version']);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MapEditor(
          session: session,
          controller: widget.ctl,
          fromPrep: asset,
        ),
      ),
    );
    if (mounted && jsNum(asMap(session.state['scene'])['version']) != before) {
      final saved = await widget.ctl.saveNow();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(saved ? '地图已更新并保存' : '地图已更新，请重试保存主持档')),
        );
      }
    }
  }

  Widget art(Data image) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    key: ValueKey('prep.image.${image["id"]}'),
    leading: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: _PreviewTile(image),
    ),
    title: Text(
      roomText(image['name']),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: const Text('预览、遮罩与发布'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => picture(image),
  );

  Widget entry(
    Data row,
    List<Data> units,
    List<Data> assets,
    Map<Object?, Data> index,
  ) {
    final encounter = row.containsKey('actorIds');
    final refs = asList(row['actorIds']);
    final ids = {row['id'], ...refs, ...asList(row['sceneIds'])};
    final linked = assets
        .where((a) => asList(a['links']).any(ids.contains))
        .toList();
    final text = roomText(encounter ? row['description'] : row['note']);
    final scenes = asList(row['scenes']).join('、');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [row['prepTitle'], if (scenes.isNotEmpty) scenes].join('  /  '),
              style: const TextStyle(color: _soft, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              roomText(row['name']),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: _gold,
              ),
            ),
            if (encounter) ...[
              const SizedBox(height: 6),
              Text(
                refs.isEmpty
                    ? '未指定参战者，部署时可选房间角色或其他单位'
                    : refs
                          .map((k) => index[k]?['name'] ?? '缺失单位')
                          .join('  ·  '),
              ),
              if (jsNum(row['unresolved']) > 0)
                Text(
                  '${row["unresolved"]} 个关联单位缺失，请手动补选',
                  style: const TextStyle(color: _gold),
                ),
              if (text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(text),
                ),
            ] else ...[
              Text(_statLine(row)),
              if (row['missingStats'] == true)
                const Text('数值有缺项，部署前请核对', style: TextStyle(color: _gold)),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: Text('资料与攻击 · ${asList(row["weapons"]).length} 项'),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [if (text.isNotEmpty) Text(text), Text(_traits(row))],
              ),
            ],
            if (linked.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('关联图片 · ${linked.length} 张'),
                children: linked.map(art).toList(),
              ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              key: ValueKey('prep.deploy.${row["id"]}'),
              onPressed: () => deploy(row, units),
              icon: Icon(
                encounter ? Icons.shield_outlined : Icons.person_add_alt,
              ),
              label: Text(encounter ? '部署遭遇' : '部署单位'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final read = session.hostRead;
      if (read == null || !widget.ctl.canImportPrep) {
        return const Scaffold(appBar: null, body: Center(child: CloseButton()));
      }
      final units = read.localActors
          .where((e) => e['fromPrepPack'] == true)
          .toList();
      final index = {for (final e in units) e['id']: e};
      final images = read.localAssets
          .where((e) => e['fromPrepPack'] == true)
          .toList();
      final groups = [
        read.localEncounters,
        for (final kind in ['npc', 'monster'])
          units.where((u) => u['kind'] == kind).toList(),
        images,
      ];
      final empty = groups.every((g) => g.isEmpty);
      final query = search.text.trim().toLowerCase();
      final shown = groups[tab]
          .where(
            (e) => [
              e['name'],
              e['prepTitle'],
              ...asList(e['scenes']),
              for (final id in asList(e['actorIds'])) index[id]?['name'],
            ].join(' ').toLowerCase().contains(query),
          )
          .toList();
      return Scaffold(
        appBar: AppBar(
          title: const Text('雾灯备团'),
          leading: const CloseButton(),
          actions: [
            TextButton.icon(
              key: const Key('prep.import'),
              onPressed: load,
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('导入'),
            ),
          ],
        ),
        body: SafeArea(
          child: empty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.menu_book_rounded,
                          color: _gold,
                          size: 58,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'DM 私有资料库',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 21,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '读取 D&D 5E 备团包，按战斗场景部署 NPC 和怪物。图片可以先设遮罩，再发布到桌面。',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: load,
                          icon: const Icon(Icons.folder_open),
                          label: const Text('导入雾灯备团包'),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '支持 JSON、ZIP、分享链接和首页资料库',
                          style: TextStyle(color: _soft, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                      child: TextField(
                        controller: search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: '查找模组、地点、单位或图片',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => setState(search.clear),
                                ),
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          for (final item in const [
                            '遭遇',
                            'NPC',
                            '怪物',
                            '图片',
                          ].indexed)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: ChoiceChip(
                                label: Text(
                                  '${item.$2} ${groups[item.$1].length}',
                                ),
                                showCheckmark: false,
                                selected: tab == item.$1,
                                onSelected: (_) =>
                                    setState(() => tab = item.$1),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        '仅 DM 可见  ·  导入和预览不会改变桌面',
                        style: TextStyle(color: _soft, fontSize: 12),
                      ),
                    ),
                    Expanded(
                      child: shown.isEmpty
                          ? const Center(child: Text('没有匹配资料'))
                          : ListView.builder(
                              key: PageStorageKey('prep.$tab.$query'),
                              padding: const EdgeInsets.all(12),
                              itemCount: shown.length,
                              itemBuilder: (_, i) => tab == 3
                                  ? Card(child: art(shown[i]))
                                  : entry(shown[i], units, images, index),
                            ),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}

class _PreviewTile extends StatelessWidget {
  const _PreviewTile(this.image);
  final Data image;
  @override
  Widget build(BuildContext context) {
    try {
      return Image.memory(
        base64Decode(roomText(image['data']).split(',').last),
        width: 74,
        height: 52,
        cacheWidth: 160,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
      );
    } on FormatException {
      return const Icon(Icons.broken_image);
    }
  }
}
