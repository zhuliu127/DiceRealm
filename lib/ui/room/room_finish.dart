// Rule-specific paint and colors. No changes to the user's global skin.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@immutable
class RoomFinish extends ThemeExtension<RoomFinish> {
  const RoomFinish._(this.dragon);
  static const investigation = RoomFinish._(false);
  static const adventure = RoomFinish._(true);
  final bool dragon;

  static RoomFinish? of(BuildContext context) =>
      Theme.of(context).extension<RoomFinish>();

  Color get night => dragon ? const Color(0xff160f17) : const Color(0xff061616);
  Color get base => dragon ? const Color(0xff2b1d24) : const Color(0xff102625);
  Color get raised =>
      dragon ? const Color(0xff43272d) : const Color(0xff1a3a37);
  Color get well => dragon ? const Color(0xff20161d) : const Color(0xff0a1e1e);
  Color get ink => dragon ? const Color(0xfffff2da) : const Color(0xffe4f2ea);
  Color get soft => dragon ? const Color(0xffd7baac) : const Color(0xffa4c8bf);
  Color get metal => dragon ? const Color(0xffffcf81) : const Color(0xffe4c287);
  Color get action => dragon ? metal : const Color(0xff88e2c6);
  Color get selected =>
      dragon ? const Color(0xff783137) : const Color(0xff23534a);
  Color get line => dragon ? const Color(0xff774940) : const Color(0xff3f6259);
  String get _name => dragon ? 'dnd' : 'coc';
  String art(String kind) => 'assets/images/$_name/${_name}_$kind.webp';

  @override
  RoomFinish copyWith({bool? dragon}) =>
      (dragon ?? this.dragon) ? adventure : investigation;
  @override
  RoomFinish lerp(covariant RoomFinish? other, double t) =>
      other == null || t < .5 ? this : other;

  // Preserve text metrics, shape dimensions, control density and hit targets.
  ThemeData theme(ThemeData source) {
    final cs = const ColorScheme.dark().copyWith(
      primary: action,
      onPrimary: night,
      primaryContainer: selected,
      onPrimaryContainer: ink,
      secondary: dragon ? const Color(0xffffb390) : metal,
      onSecondary: night,
      secondaryContainer: raised,
      onSecondaryContainer: ink,
      tertiary: metal,
      onTertiary: night,
      surface: base,
      onSurface: ink,
      onSurfaceVariant: soft,
      surfaceContainerLowest: night,
      surfaceContainerLow: well,
      surfaceContainer: base,
      surfaceContainerHigh: raised,
      surfaceContainerHighest: raised,
      outline: soft,
      outlineVariant: line,
      inverseSurface: ink,
      onInverseSurface: night,
      inversePrimary: selected,
      surfaceTint: Colors.transparent,
      error: const Color(0xffffa69a),
    );
    TextTheme paper(TextTheme t) {
      final text = t.apply(bodyColor: ink, displayColor: ink);
      return text.copyWith(
        titleSmall: text.titleSmall?.copyWith(color: metal),
        titleMedium: text.titleMedium?.copyWith(color: metal),
        bodySmall: text.bodySmall?.copyWith(color: soft),
      );
    }

    final field = source.inputDecorationTheme;
    OutlineInputBorder edge(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(7),
          borderSide: BorderSide(color: color, width: width),
        );
    final bright = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.disabled)
          ? soft.withValues(alpha: .5)
          : action,
    );
    final fill = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.disabled) ? raised : action,
    );
    final onFill = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.disabled) ? soft : night,
    );
    return source.copyWith(
      extensions: (Map.of(source.extensions)..[type] = this).values,
      colorScheme: cs,
      primaryColor: action,
      canvasColor: base,
      scaffoldBackgroundColor: night,
      dividerColor: line,
      disabledColor: soft.withValues(alpha: .52),
      hintColor: soft,
      splashColor: action.withValues(alpha: .12),
      highlightColor: action.withValues(alpha: .08),
      iconTheme: source.iconTheme.copyWith(color: ink),
      textTheme: paper(source.textTheme),
      primaryTextTheme: paper(source.primaryTextTheme),
      appBarTheme: source.appBarTheme.copyWith(
        backgroundColor: night,
        foregroundColor: metal,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: source.appBarTheme.titleTextStyle?.copyWith(color: ink),
      ),
      cardColor: base,
      cardTheme: source.cardTheme.copyWith(
        color: base,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: line),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: action,
        selectionHandleColor: action,
        selectionColor: action.withValues(alpha: .28),
      ),
      inputDecorationTheme: field.copyWith(
        filled: true,
        fillColor: well,
        labelStyle: (field.labelStyle ?? const TextStyle()).copyWith(
          color: soft,
        ),
        floatingLabelStyle: (field.labelStyle ?? const TextStyle()).copyWith(
          color: action,
        ),
        hintStyle: (field.hintStyle ?? const TextStyle()).copyWith(color: soft),
        enabledBorder: edge(line),
        focusedBorder: edge(action, 1.2),
        errorBorder: edge(cs.error),
        border: edge(line),
      ),
      chipTheme: source.chipTheme.copyWith(
        backgroundColor: well,
        selectedColor: selected,
        disabledColor: base,
        side: BorderSide(color: line),
        checkmarkColor: action,
        labelStyle: source.chipTheme.labelStyle?.copyWith(color: ink),
        secondaryLabelStyle: source.chipTheme.secondaryLabelStyle?.copyWith(
          color: metal,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: (source.textButtonTheme.style ?? const ButtonStyle()).copyWith(
          foregroundColor: bright,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: (source.filledButtonTheme.style ?? const ButtonStyle()).copyWith(
          foregroundColor: onFill,
          backgroundColor: fill,
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: (source.outlinedButtonTheme.style ?? const ButtonStyle())
            .copyWith(
              foregroundColor: bright,
              side: WidgetStatePropertyAll(BorderSide(color: line)),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
      ),
      dialogTheme: source.dialogTheme.copyWith(backgroundColor: base),
      bottomSheetTheme: source.bottomSheetTheme.copyWith(
        backgroundColor: base,
        modalBackgroundColor: base,
      ),
      snackBarTheme: source.snackBarTheme.copyWith(
        backgroundColor: raised,
        contentTextStyle: source.snackBarTheme.contentTextStyle?.copyWith(
          color: ink,
        ),
      ),
      dividerTheme: source.dividerTheme.copyWith(color: line),
      progressIndicatorTheme: source.progressIndicatorTheme.copyWith(
        color: action,
      ),
      sliderTheme: source.sliderTheme.copyWith(
        activeTrackColor: action,
        inactiveTrackColor: line,
        thumbColor: metal,
      ),
    );
  }

  Widget scope(BuildContext context, WidgetBuilder builder) {
    if (of(context) == this) return builder(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: theme(Theme.of(context)),
        child: Builder(builder: builder),
      ),
    );
  }

  Widget backdrop(Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: night,
      image: DecorationImage(
        image: AssetImage(art('game_bg_9x16')),
        fit: BoxFit.cover,
        opacity: dragon ? .40 : .59,
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [night.withValues(alpha: .08), night.withValues(alpha: .55)],
        ),
      ),
      child: child,
    ),
  );

  Widget heading({bool lobby = false}) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(lobby ? 12 : 10),
      border: Border.all(color: metal.withValues(alpha: .55)),
      gradient: LinearGradient(
        colors: [
          night.withValues(alpha: .35),
          Colors.transparent,
          night.withValues(alpha: .2),
        ],
      ),
    ),
    child: Image.asset(
      art(lobby ? 'lobby_header_16x9' : 'scene_16x9'),
      fit: BoxFit.cover,
      alignment: Alignment(0, lobby ? -.14 : (dragon ? -.50 : -.94)),
      excludeFromSemantics: true,
    ),
  );

  BoxDecoration get bar => BoxDecoration(
    gradient: LinearGradient(
      colors: [raised, base, well],
      stops: const [0, .53, 1],
    ),
  );

  BoxDecoration button({
    bool hot = false,
    bool enabled = true,
    double radius = 8,
  }) {
    final colors = !enabled
        ? [well, base]
        : hot
        ? [
            Color.lerp(action, Colors.white, .22)!,
            action,
            dragon ? const Color(0xffd89240) : const Color(0xff55b299),
          ]
        : [Color.lerp(raised, selected, .4)!, raised, base];
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ),
    );
  }

  BoxDecoration buttonEdge({
    bool hot = false,
    bool enabled = true,
    double radius = 8,
  }) => BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: hot && enabled
          ? ink.withValues(alpha: .65)
          : enabled
          ? line
          : line.withValues(alpha: .35),
    ),
  );

  // A paint-only empty state. Never covers a map, a drawing or a marker.
  Widget get emptyScene => DecoratedBox(
    decoration: BoxDecoration(
      color: night,
      image: DecorationImage(
        image: AssetImage(art('scene_16x9')),
        fit: BoxFit.cover,
        alignment: Alignment(dragon ? -.08 : 0, dragon ? -.28 : -.94),
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          radius: .77,
          colors: [
            night.withValues(alpha: .87),
            night.withValues(alpha: .22),
            night.withValues(alpha: .49),
          ],
          stops: const [0, .56, 1],
        ),
      ),
      child: CustomPaint(painter: RoomEtching(this, scene: true)),
    ),
  );
}

// All paths are clipped to the existing surface. No intrinsic size or padding.
class RoomEtching extends CustomPainter {
  const RoomEtching(this.finish, {this.scene = false});
  final RoomFinish finish;
  final bool scene;
  @override
  void paint(Canvas c, Size s) {
    if (s.shortestSide < 2) return;
    final w = s.width, h = s.height;
    final f = finish;
    final rect = Offset.zero & s;
    final shape = RRect.fromRectAndRadius(
      rect.deflate(.55),
      Radius.circular(scene ? 7 : 11),
    );
    c.save();
    c.clipRRect(shape);
    if (!scene) {
      c.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(f.raised, f.selected, .18)!, f.base, f.well],
            stops: const [0, .45, 1],
          ).createShader(rect),
      );
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = f.metal.withValues(alpha: scene ? .5 : .32);
    c.drawRRect(shape, pen);
    if (w > 78 && h > 39) {
      for (final right in [false, true]) {
        c.save();
        if (right) {
          c.translate(w, 0);
          c.scale(-1, 1);
        }
        pen.color = f.metal.withValues(alpha: .72);
        c.drawPath(
          Path()
            ..moveTo(2, 24)
            ..lineTo(2, 12)
            ..lineTo(12, 2)
            ..lineTo(31, 2),
          pen,
        );
        if (f.dragon) {
          c.drawPath(
            Path()
              ..moveTo(4, 15)
              ..quadraticBezierTo(8, 6, 23, 5)
              ..quadraticBezierTo(10, 10, 4, 15),
            pen,
          );
        } else {
          c.drawPath(
            Path()
              ..moveTo(4, 19)
              ..lineTo(4, 13)
              ..lineTo(13, 4)
              ..lineTo(22, 4),
            pen,
          );
        }
        c.restore();
      }
    }
    if (!scene && w > 137 && h > 78) {
      final r = math.min(45.0, h * .39);
      c.save();
      c.translate(w - .95 * r, 1.08 * r);
      pen.color = f.metal.withValues(alpha: .105);
      _stamp(c, pen, r);
      c.restore();
    }
    if (scene && w > 145 && h > 80) {
      final r = math.min(w * .39, h * .42);
      c.translate(w / 2, h / 2);
      pen.color = f.metal.withValues(alpha: .23);
      c.drawCircle(Offset.zero, r, pen);
      c.drawCircle(Offset.zero, r * .94, pen);
      for (int i = 0; i < 72; i++) {
        c.drawLine(
          Offset(0, -r),
          Offset(0, -r * (i % 6 == 0 ? .88 : .96)),
          pen,
        );
        c.rotate(math.pi / 36);
      }
    }
    c.restore();
  }

  void _stamp(Canvas c, Paint pen, double r) {
    c.drawCircle(Offset.zero, r, pen);
    c.drawCircle(Offset.zero, .88 * r, pen);
    if (finish.dragon) {
      Offset at(int i) =>
          Offset.fromDirection(-math.pi / 2 + i * math.pi / 3, .81 * r);
      Offset inner(int i) =>
          Offset.fromDirection(math.pi / 6 + i * 2 * math.pi / 3, .53 * r);
      c.drawPath(Path()..addPolygon(List.generate(6, at), true), pen);
      c.drawPath(Path()..addPolygon(List.generate(3, inner), true), pen);
      for (var i = 0; i < 3; i++) {
        for (int j = 1; j <= 3; j++) {
          c.drawLine(inner(i), at(2 * i + j), pen);
        }
      }
    } else {
      for (int i = 0; i < 32; i++) {
        c.drawLine(
          Offset(0, -.88 * r),
          Offset(0, -(i.isEven ? .68 : .78) * r),
          pen,
        );
        c.rotate(math.pi / 16);
      }
      c.drawPath(
        Path()
          ..moveTo(-.70 * r, 0)
          ..quadraticBezierTo(0, -.68 * r, .70 * r, 0)
          ..quadraticBezierTo(0, .68 * r, -.70 * r, 0),
        pen,
      );
      c.drawCircle(Offset.zero, r * .31, pen);
      c.drawCircle(Offset.zero, r * .15, pen);
    }
  }

  @override
  bool shouldRepaint(RoomEtching oldDelegate) =>
      finish != oldDelegate.finish || scene != oldDelegate.scene;
}

// Keep the original one-pixel border inset of the D&D information cards.
class AdventurePanel extends Decoration {
  const AdventurePanel();

  @override
  EdgeInsetsGeometry get padding => const EdgeInsets.all(1);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _AdventurePainter();
}

class _AdventurePainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    const RoomEtching(RoomFinish.adventure).paint(canvas, size);
    canvas.restore();
  }
}
