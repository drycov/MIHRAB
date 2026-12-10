import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../app/theme.dart';

/// Thin geometric star used as a focal ornament.
class IslamicStar extends StatelessWidget {
  const IslamicStar({
    super.key,
    this.size = 28,
    this.color,
    this.strokeWidth = 1.2,
  });

  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = color ?? (dark ? MihrabTokens.gold : MihrabTokens.emerald);
    return CustomPaint(
      size: Size.square(size),
      painter: _StarPainter(c, strokeWidth),
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color, this.strokeWidth);
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeJoin = StrokeJoin.round;

    // 8-point geometric star (two squares)
    Path square(double rotation) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = rotation + i * math.pi / 2;
        final p = Offset(
          center.dx + r * math.cos(a),
          center.dy + r * math.sin(a),
        );
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      return path;
    }

    canvas.drawPath(square(-math.pi / 4), paint);
    canvas.drawPath(square(0), paint);
    canvas.drawCircle(center, r * 0.22, paint);
  }

  @override
  bool shouldRepaint(covariant _StarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// Horizontal divider with a central star.
class IslamicDivider extends StatelessWidget {
  const IslamicDivider({super.key, this.padding = 12});

  final double padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color =
        dark
            ? MihrabTokens.gold.withValues(alpha: 0.35)
            : MihrabTokens.emerald.withValues(alpha: 0.22);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: padding),
      child: Row(
        children: [
          Expanded(child: Divider(color: color, thickness: 0.8)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: IslamicStar(size: 14, color: color, strokeWidth: 1),
          ),
          Expanded(child: Divider(color: color, thickness: 0.8)),
        ],
      ),
    );
  }
}

/// Section label: small star, uppercase tracked text and a fading gold rule.
class IslamicSectionTitle extends StatelessWidget {
  const IslamicSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        dark
            ? MihrabTokens.gold.withValues(alpha: 0.7)
            : MihrabTokens.emerald.withValues(alpha: 0.55);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
      child: Row(
        children: [
          IslamicStar(size: 11, color: accent, strokeWidth: 1),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                letterSpacing: 1.8,
                fontWeight: FontWeight.w600,
                color: dark ? MihrabTokens.goldSoft : MihrabTokens.muted,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 0.8,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accent, accent.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft card shell used across secondary screens.
class IslamicCard extends StatelessWidget {
  const IslamicCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.only(bottom: 10),
    this.highlighted = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color:
            highlighted
                ? MihrabTokens.emerald
                : (dark
                    ? MihrabTokens.emerald.withValues(alpha: 0.4)
                    : MihrabTokens.paper),
        borderRadius: BorderRadius.circular(MihrabTokens.radius),
        border: Border.all(
          color:
              highlighted
                  ? MihrabTokens.gold.withValues(alpha: 0.4)
                  : (dark
                      ? MihrabTokens.gold.withValues(alpha: 0.1)
                      : MihrabTokens.emerald.withValues(alpha: 0.07)),
        ),
        boxShadow:
            highlighted
                ? [
                  BoxShadow(
                    color: MihrabTokens.emeraldDeep.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
                : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(MihrabTokens.radius),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Mihrab niche for hero blocks: pointed arch, emerald gradient, faint
/// girih pattern and a double gold outline.
class MihrabFrame extends StatelessWidget {
  const MihrabFrame({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(24, 44, 24, 28),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
        final shape = PointedArchBorder(
          archHeight: (width * 0.24).clamp(48.0, 96.0),
          bottomRadius: MihrabTokens.radiusLg,
          side: BorderSide(
            color: MihrabTokens.gold.withValues(alpha: 0.42),
            width: 1.2,
          ),
        );
        return DecoratedBox(
          decoration: ShapeDecoration(
            shape: shape,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                MihrabTokens.emeraldSoft,
                MihrabTokens.emerald,
                MihrabTokens.emeraldDeep,
              ],
            ),
            shadows: [
              BoxShadow(
                color: MihrabTokens.emeraldDeep.withValues(alpha: 0.4),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipPath(
                  clipper: ShapeBorderClipper(shape: shape),
                  child: CustomPaint(
                    painter: GirihPatternPainter(
                      color: MihrabTokens.gold.withValues(alpha: 0.07),
                      cell: 44,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: CustomPaint(
                    painter: _ShapeOutlinePainter(
                      shape.copyWith(
                        archHeight: shape.archHeight - 4,
                        bottomRadius: shape.bottomRadius - 5,
                        side: BorderSide(
                          color: MihrabTokens.gold.withValues(alpha: 0.18),
                          width: 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: Padding(padding: padding, child: child),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Outline of a pointed (lancet) arch: straight sides, two curves meeting
/// at an apex, rounded bottom corners.
class PointedArchBorder extends OutlinedBorder {
  const PointedArchBorder({
    this.archHeight = 64,
    this.bottomRadius = MihrabTokens.radius,
    super.side,
  });

  /// Height of the curved part above the springing line.
  final double archHeight;
  final double bottomRadius;

  @override
  PointedArchBorder copyWith({
    BorderSide? side,
    double? archHeight,
    double? bottomRadius,
  }) => PointedArchBorder(
    side: side ?? this.side,
    archHeight: archHeight ?? this.archHeight,
    bottomRadius: bottomRadius ?? this.bottomRadius,
  );

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  Path _path(Rect rect) {
    final w = rect.width, h = rect.height;
    final arch = archHeight.clamp(0.0, h * 0.9).toDouble();
    final r =
        bottomRadius.clamp(0.0, math.min(w / 2, (h - arch) / 2)).toDouble();
    final l = rect.left, t = rect.top, cx = rect.center.dx;
    return Path()
      ..moveTo(l, t + arch)
      ..cubicTo(l, t + arch * 0.42, cx - w * 0.2, t + arch * 0.12, cx, t)
      ..cubicTo(
        cx + w * 0.2,
        t + arch * 0.12,
        l + w,
        t + arch * 0.42,
        l + w,
        t + arch,
      )
      ..lineTo(l + w, t + h - r)
      ..arcToPoint(Offset(l + w - r, t + h), radius: Radius.circular(r))
      ..lineTo(l + r, t + h)
      ..arcToPoint(Offset(l, t + h - r), radius: Radius.circular(r))
      ..close();
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.strokeInset));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(_path(rect.inflate(side.strokeOffset / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => PointedArchBorder(
    side: side.scale(t),
    archHeight: archHeight * t,
    bottomRadius: bottomRadius * t,
  );

  @override
  bool operator ==(Object other) =>
      other is PointedArchBorder &&
      other.side == side &&
      other.archHeight == archHeight &&
      other.bottomRadius == bottomRadius;

  @override
  int get hashCode => Object.hash(side, archHeight, bottomRadius);
}

class _ShapeOutlinePainter extends CustomPainter {
  _ShapeOutlinePainter(this.shape);
  final ShapeBorder shape;

  @override
  void paint(Canvas canvas, Size size) =>
      shape.paint(canvas, Offset.zero & size);

  @override
  bool shouldRepaint(covariant _ShapeOutlinePainter old) => old.shape != shape;
}

/// Girih lattice: eight-point stars on a square grid, small diamonds at the
/// cell corners and straight bands joining them.
class GirihPatternPainter extends CustomPainter {
  const GirihPatternPainter({required this.color, this.cell = 56});

  final Color color;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..strokeJoin = StrokeJoin.round;
    final path = Path();
    final star = cell * 0.3;
    final diamond = cell * 0.1;

    void polygon(Offset c, double r, double rotation, int sides) {
      for (var i = 0; i <= sides; i++) {
        final a = rotation + i * 2 * math.pi / sides;
        final p = c + Offset(r * math.cos(a), r * math.sin(a));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
    }

    final cols = (size.width / cell).ceil() + 1;
    final rows = (size.height / cell).ceil() + 1;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final c = Offset((x + 0.5) * cell, (y + 0.5) * cell);
        polygon(c, star, 0, 4);
        polygon(c, star, math.pi / 4, 4);
        // Corner diamond and bands from the star's axis tips to it.
        final corner = Offset(x * cell, y * cell);
        polygon(corner, diamond, math.pi / 4, 4);
        for (final d in const [
          Offset(1, 0),
          Offset(-1, 0),
          Offset(0, 1),
          Offset(0, -1),
        ]) {
          final tip = c + d * star;
          final mid = c + d * (cell / 2);
          path
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(mid.dx, mid.dy);
        }
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant GirihPatternPainter old) =>
      old.color != color || old.cell != cell;
}

/// Page background: scaffold colour with a barely visible girih lattice.
/// Applied to every route by the theme's page transitions.
class IslamicBackground extends StatelessWidget {
  const IslamicBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: dark ? MihrabTokens.background : MihrabTokens.cream,
      child: CustomPaint(
        isComplex: true,
        painter: GirihPatternPainter(
          color:
              dark
                  ? MihrabTokens.gold.withValues(alpha: 0.045)
                  : MihrabTokens.emerald.withValues(alpha: 0.045),
        ),
        child: child,
      ),
    );
  }
}

/// Icon or number inside an eight-point star (rub el hizb) — leading badge
/// for rows, like ayah markers in a mushaf.
class IslamicStarBadge extends StatelessWidget {
  const IslamicStarBadge({
    super.key,
    required IconData this.icon,
    this.active = false,
    this.size = 42,
  }) : label = null;

  const IslamicStarBadge.number(
    int number, {
    super.key,
    this.active = false,
    this.size = 42,
  }) : icon = null,
       label = '$number';

  final IconData? icon;
  final String? label;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark || active ? MihrabTokens.gold : MihrabTokens.emerald;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _StarBadgePainter(
          fill:
              active
                  ? MihrabTokens.gold.withValues(alpha: 0.16)
                  : accent.withValues(alpha: dark ? 0.08 : 0.07),
          stroke: accent.withValues(alpha: active ? 0.75 : 0.35),
        ),
        child: Center(
          child:
              icon != null
                  ? Icon(icon, size: size * 0.45, color: accent)
                  : Text(
                    label!,
                    style: TextStyle(
                      color: accent,
                      fontSize: size * (label!.length > 2 ? 0.27 : 0.32),
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
        ),
      ),
    );
  }
}

class _StarBadgePainter extends CustomPainter {
  _StarBadgePainter({required this.fill, required this.stroke});
  final Color fill, stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1;
    final path = Path();
    for (final rotation in const [0.0, math.pi / 4]) {
      for (var i = 0; i <= 4; i++) {
        final a = rotation + i * math.pi / 2 + math.pi / 4;
        final p = c + Offset(r * 0.86 * math.cos(a), r * 0.86 * math.sin(a));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
    }
    path.fillType = PathFillType.nonZero;
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _StarBadgePainter old) =>
      old.fill != fill || old.stroke != stroke;
}
