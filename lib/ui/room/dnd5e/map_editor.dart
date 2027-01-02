// ============================================================
// 地图编辑。遮罩先在 DM 端栅格化，原图与编辑记录只存主持档。
import 'dart:convert';

import '../room_text.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../domain/js_compat.dart';
import '../../../domain/room_types.dart';
import '../room_session.dart';
import '../room_controller.dart';

class MapEditor extends StatefulWidget {
  const MapEditor({
    super.key,
    required this.session,
    required this.controller,
    this.fromPrep,
  });
  final Map<String, Object?>? fromPrep;
  final RoomSession session;
  final RoomController controller;
  @override
  State<MapEditor> createState() => _MapState();
}

class _MapState extends State<MapEditor> {
  bool get dm => widget.session.role == RoomRole.kp;
  late final scene = asMap(widget.session.state['scene']);
  late final name = TextEditingController(
    text: roomText(scene['name'] ?? '探索地图'),
  );
  String source = '', tool = '移动';
  final label = TextEditingController();
  ui.Image? decoded;
  bool busy = false;
  String? error;
  final fog = <String>{};
  final pins = <Map<String, Object?>>[];
  final zoom = TransformationController();
  @override
  void initState() {
    super.initState();
    if (dm && widget.fromPrep != null) {
      // 素材名可能包含谜底，公开标题由 DM 另行填写。
      name.text = '探索地图';
      load(roomText(widget.fromPrep!['data']), fresh: true);
      return;
    }
    final original = widget.session.hostRead?.localAssets
        .where((e) => e['type'] == 'dnd.original')
        .firstOrNull;
    source = roomText(original?['image'] ?? scene['image'] ?? '');
    fog.addAll(asList(original?['fog']).map(roomText));
    pins.addAll(asList(original?['pins']).map(asMap));
    if (source.isNotEmpty) load(source);
  }

  @override
  void dispose() {
    decoded?.dispose();
    zoom.dispose();
    name.dispose();
    label.dispose();
    super.dispose();
  }

  Future<void> load(String raw, {bool fresh = false}) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final bytes = base64Decode(raw.split(',').last);
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (w, h) {
          if (math.max(w, h) <= 1600) return const ui.TargetImageSize();
          return w >= h
              ? const ui.TargetImageSize(width: 1600)
              : const ui.TargetImageSize(height: 1600);
        },
      );
      late final ui.Image image;
      try {
        image = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
      if (!mounted) {
        image.dispose();
        return;
      }
      decoded?.dispose();
      decoded = image;
      source = raw;
      if (fresh) {
        fog.clear();
        pins.clear();
        tool = '移动';
        zoom.value = Matrix4.identity();
      }
    } catch (_) {
      error = '图片无法读取，请改用 JPG、PNG 或 WebP';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pick() async {
    final raw = await widget.controller.pickImage(maxBytes: 3 * 1024 * 1024);
    if (!mounted) return;
    if (raw == null) {
      setState(() => error = '未选择图片或图片超过 3 MB');
      return;
    }
    await load(raw, fresh: true);
  }

  Future<void> publish({bool clear = false}) async {
    if (busy || !dm) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      String result = '';
      if (!clear) {
        final image = decoded!;
        var width = image.width;
        for (var i = 0; i < 5; i++) {
          final size = Size(
            width.toDouble(),
            math
                .max(1, (width * image.height / image.width).round())
                .toDouble(),
          );
          final rec = ui.PictureRecorder();
          final painter = _Board(image, fog, pins, false);
          painter.paint(Canvas(rec), size);
          final picture = rec.endRecording();
          final rendered = await picture.toImage(
            size.width.toInt(),
            size.height.toInt(),
          );
          picture.dispose();
          final png = await rendered.toByteData(format: ui.ImageByteFormat.png);
          rendered.dispose();
          if (png != null && png.lengthInBytes < 1350000) {
            result =
                'data:image/png;base64,${base64Encode(png.buffer.asUint8List())}';
            break;
          }
          width = math.max(1, (width * 0.75).round());
        }
        if (result.isEmpty) throw StateError('图片过大，请选择较小的地图');
      }
      if (!mounted) return;
      final version = jsNum(scene['version']);
      await widget.session.hostAction('dnd.map', {
        'sessionId': asMap(widget.session.state['meta'])['sessionId'],
        'source': clear ? '' : source,
        'image': result,
        'name': name.text,
        'version': version,
        'fog': fog.toList(),
        'pins': pins,
      });
      if (!mounted) return;
      if (jsNum(asMap(widget.session.state['scene'])['version']) !=
          version + 1) {
        throw StateError('发布失败，请重新打开地图');
      }
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void touch(Offset p, Size size) {
    if (!dm || tool == '移动' || busy) return;
    final x = (p.dx / size.width).clamp(0.0, 0.99999);
    final y = (p.dy / size.height).clamp(0.0, 0.99999);
    final key = '${(x * 16).floor()},${(y * 12).floor()}';
    setState(() {
      switch (tool) {
        case '遮盖':
          fog.add(key);
        case '揭开':
          fog.remove(key);
        case '标记':
          if (pins.length >= 40) {
            error = '地图最多放置 40 个标记';
            return;
          }
          pins.add({
            'x': x,
            'y': y,
            'label': label.text.trim().isEmpty
                ? '${pins.length + 1}'
                : label.text.trim(),
          });
        case '删除':
          pins.removeWhere(
            (pin) =>
                ((pin['x'] as num) - x).abs() < 0.05 &&
                ((pin['y'] as num) - y).abs() < 0.06,
          );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = decoded;
    return Scaffold(
      appBar: AppBar(
        title: Text(dm ? '地图与遮罩' : name.text),
        actions: [
          if (dm)
            IconButton(
              onPressed: busy ? null : pick,
              tooltip: '更换地图',
              icon: const Icon(Icons.add_photo_alternate_outlined),
            ),
          if (dm && image != null)
            TextButton(
              onPressed: busy ? null : publish,
              child: const Text('发布'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (busy) const LinearProgressIndicator(),
            Expanded(
              child: image == null
                  ? Center(
                      child: dm
                          ? FilledButton.icon(
                              onPressed: busy ? null : pick,
                              icon: const Icon(Icons.image_outlined),
                              label: const Text('选择地图 · 不超过 3 MB'),
                            )
                          : const Text('暂无公开地图'),
                    )
                  : Center(
                      child: AspectRatio(
                        aspectRatio: image.width / image.height,
                        child: LayoutBuilder(
                          builder: (_, box) {
                            final size = box.biggest;
                            return InteractiveViewer(
                              transformationController: zoom,
                              panEnabled: tool == '移动',
                              scaleEnabled: tool == '移动',
                              maxScale: 8,
                              child: GestureDetector(
                                onTapDown: (d) => touch(d.localPosition, size),
                                onPanUpdate: ['遮盖', '揭开'].contains(tool)
                                    ? (d) => touch(d.localPosition, size)
                                    : null,
                                child: CustomPaint(
                                  size: size,
                                  painter: _Board(image, fog, pins, dm),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
            ),
            if (dm && image != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .38,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      TextField(
                        controller: tool == '标记' ? label : name,
                        maxLength: tool == '标记' ? 6 : 32,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: tool == '标记' ? '标记或棋子名称' : '场景名称',
                          counterText: '',
                        ),
                      ),
                      const Text(
                        '半透明区域对玩家完全遮挡。点击发布后更新全桌。',
                        style: TextStyle(fontSize: 12),
                      ),
                      Wrap(
                        spacing: 5,
                        children: [
                          for (final t in ['移动', '遮盖', '揭开', '标记', '删除'])
                            ChoiceChip(
                              label: Text(t),
                              selected: t == tool,
                              onSelected: (_) => setState(() => tool = t),
                            ),
                        ],
                      ),
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: () => setState(() {
                              for (var x = 0; x < 16; x++) {
                                for (var y = 0; y < 12; y++) {
                                  fog.add('$x,$y');
                                }
                              }
                            }),
                            child: const Text('全遮'),
                          ),
                          TextButton(
                            onPressed: () => setState(fog.clear),
                            child: const Text('全开'),
                          ),
                          TextButton(
                            onPressed: () => publish(clear: true),
                            child: const Text('收回地图'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Board extends CustomPainter {
  final ui.Image image;
  final Set<String> fog;
  final List<Map<String, Object?>> pins;
  final bool editing;
  _Board(this.image, this.fog, this.pins, this.editing);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      rect,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final w = size.width / 16, h = size.height / 12;
    final mask = Paint()
      ..color = editing ? const Color(0x9910192a) : const Color(0xff10192a)
      ..isAntiAlias = false;
    for (final key in fog) {
      final pair = key.split(',');
      if (pair.length != 2) continue;
      final x = int.tryParse(pair.first), y = int.tryParse(pair.last);
      if (x == null || y == null) continue;
      canvas.drawRect(
        Rect.fromLTWH(x * w, y * h, w, h).inflate(editing ? 0 : 1),
        mask,
      );
    }
    for (final p in pins) {
      final x = p['x'], y = p['y'];
      if (x is! num || y is! num) continue;
      if (fog.contains('${(x * 16).floor()},${(y * 12).floor()}')) continue;
      final at = Offset(x * size.width, y * size.height);
      final text = TextPainter(
        text: TextSpan(
          text: roomText(p['label']),
          style: TextStyle(
            fontSize: size.shortestSide * .045,
            color: Colors.black,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: at,
            width: text.width + 8,
            height: text.height + 4,
          ),
          const Radius.circular(7),
        ),
        Paint()..color = const Color(0xffffd28c),
      );
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(_Board old) => true;
}
