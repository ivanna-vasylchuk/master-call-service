// Схематична карта Києва з прототипу ПР 3 (Кіра, крок 4 «Адреса»): 10 районів, Дніпро, вибір району дотиком.
import 'package:flutter/material.dart';

import 'theme.dart';

const _p = <String, Offset>{
  'A': Offset(110, 40), 'B': Offset(198, 30), 'C': Offset(204, 100), 'D': Offset(190, 128), 'E': Offset(120, 120),
  'F': Offset(95, 80), 'G': Offset(20, 70), 'H': Offset(25, 150), 'I': Offset(60, 215), 'J': Offset(126, 185),
  'K': Offset(206, 168), 'L': Offset(170, 182), 'S': Offset(190, 222), 'N': Offset(150, 238), 'O': Offset(105, 232),
  'P': Offset(210, 232), 'T': Offset(190, 256), 'U': Offset(178, 292), 'V': Offset(112, 300), 'W': Offset(60, 270),
  'X': Offset(222, 300), 'Y': Offset(236, 372), 'Z': Offset(130, 385), 'AA': Offset(50, 340), 'AB': Offset(340, 35),
  'AC': Offset(372, 110), 'AD': Offset(330, 150), 'AE': Offset(236, 150), 'AF': Offset(340, 215), 'AG': Offset(270, 250),
  'AH': Offset(375, 290), 'AI': Offset(330, 365),
};

class _District {
  final String name;
  final String label;
  final Offset center;
  final List<Offset> points;
  _District(this.name, this.label, this.center, String keys) : points = keys.split(' ').map((k) => _p[k]!).toList();

  Path get path => Path()..addPolygon(points, true);
}

final _districts = [
  _District('Голосіївський', 'Голосіїв', const Offset(130, 335), 'W V U T P X Y Z AA'),
  _District('Дарницький', 'Дарниця', const Offset(290, 310), 'P AG AF AH AI Y X'),
  _District('Деснянський', 'Деснянка', const Offset(285, 85), 'B AB AC AD AE C'),
  _District('Дніпровський', 'Дніпров.', const Offset(275, 190), 'C AE AD AF AG P K'),
  _District('Оболонський', 'Оболонь', const Offset(150, 80), 'A B C D E F'),
  _District('Печерський', 'Печерськ', const Offset(192, 208), 'L K P T S'),
  _District('Подільський', 'Поділ', const Offset(160, 152), 'E D K L J'),
  _District('Святошинський', 'Святошино', const Offset(62, 140), 'F G H I J E'),
  _District('Солом’янський', 'Солом’янка', const Offset(118, 268), 'I O N S T U V W'),
  _District('Шевченківський', 'Шевченк.', const Offset(135, 208), 'J L S N O I'),
];

String _norm(String s) => s.replaceAll('’', "'").replaceAll('ʼ', "'").toLowerCase().trim();

/// Карта районів. [selected] і [onSelect] працюють з назвами районів з бази (апостроф будь-який).
class KyivMap extends StatelessWidget {
  final String? selected;
  final ValueChanged<String> onSelect;
  final bool error;
  const KyivMap({super.key, required this.selected, required this.onSelect, this.error = false});

  static const _size = Size(400, 400);

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFE4ECF6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: error ? err : line, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(builder: (context, c) {
          final scale = (c.maxWidth / _size.width).clamp(0.1, 10.0);
          final dy = (c.maxHeight - 400 * scale) / 2;
          return GestureDetector(
            onTapUp: (d) {
              final q = Offset(d.localPosition.dx / scale, (d.localPosition.dy - dy) / scale);
              for (final dist in _districts) {
                if (dist.path.contains(q)) return onSelect(dist.name);
              }
            },
            child: CustomPaint(
              size: Size(c.maxWidth, c.maxHeight),
              painter: _MapPainter(selected == null ? null : _norm(selected!), scale, dy),
            ),
          );
        }),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  final String? selected;
  final double scale;
  final double dy;
  _MapPainter(this.selected, this.scale, this.dy);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(0, dy);
    canvas.scale(scale);
    final fill = Paint()..color = const Color(0xFFC3D3E8);
    final sel = Paint()..color = const Color(0x80D2691E);
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    final selStroke = Paint()
      ..color = choc
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    _District? chosen;
    for (final d in _districts) {
      final isSel = selected != null && _norm(d.name) == selected;
      if (isSel) chosen = d;
      canvas.drawPath(d.path, isSel ? sel : fill);
      canvas.drawPath(d.path, isSel ? selStroke : stroke);
    }
    final river = Path()
      ..moveTo(205, -30)
      ..cubicTo(203, 30, 200, 70, 204, 100)
      ..cubicTo(208, 130, 208, 190, 210, 232)
      ..cubicTo(212, 274, 230, 330, 242, 430);
    canvas.drawPath(
        river,
        Paint()
          ..color = const Color(0xFF8EB1D8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..strokeCap = StrokeCap.round);
    for (final d in _districts) {
      final tp = TextPainter(
        text: TextSpan(
          text: d.label,
          style: const TextStyle(fontFamily: 'Montserrat', fontSize: 11, fontWeight: FontWeight.w700, color: ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, d.center - Offset(tp.width / 2, tp.height / 2));
    }
    if (chosen != null) {
      // мітка над центром обраного району
      final c = chosen.center - const Offset(0, 22);
      final pin = Path()
        ..moveTo(c.dx, c.dy + 16)
        ..quadraticBezierTo(c.dx - 12, c.dy + 2, c.dx - 10, c.dy - 6)
        ..arcToPoint(Offset(c.dx + 10, c.dy - 6), radius: const Radius.circular(10))
        ..quadraticBezierTo(c.dx + 12, c.dy + 2, c.dx, c.dy + 16)
        ..close();
      canvas.drawPath(pin, Paint()..color = ink);
      canvas.drawPath(pin, Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
      canvas.drawCircle(c - const Offset(0, 4), 4, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MapPainter old) => old.selected != selected || old.scale != scale || old.dy != dy;
}
