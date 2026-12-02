// OMNIA: o anel do logo como indicador. Cada ponto é um teste: servidor
// ligado, rede da empresa e pasta conectada (nesta ordem).

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/palette.dart';

class StatusRing extends StatelessWidget {
  const StatusRing({super.key, required this.dots, this.size = 76, this.fundo});

  final List<DotState> dots;
  final double size;

  /// Cor atrás do anel (o recorte dos pontos usa ela). Padrão: cartão.
  final Color? fundo;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: StatusRingPainter(
          dots: dots,
          ring: p.text,
          cutout: fundo ?? p.panel,
          colors: DotState.values.map((s) => dotColor(s, p)).toList(),
        ),
      ),
    );
  }
}

class StatusRingPainter extends CustomPainter {
  StatusRingPainter({
    required this.dots,
    required this.ring,
    required this.cutout,
    required this.colors,
  });

  final List<DotState> dots;
  final Color ring;
  final Color cutout;

  /// Uma cor por estado, na ordem de [DotState.values].
  final List<Color> colors;

  static const List<double> _angles = [-90, 30, 150];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      36 * s,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * s
        ..color = ring,
    );
    for (var i = 0; i < _angles.length && i < dots.length; i++) {
      final a = _angles[i] * math.pi / 180;
      final c = center + Offset(math.cos(a), math.sin(a)) * (36 * s);
      canvas.drawCircle(c, 11 * s, Paint()..color = cutout);
      canvas.drawCircle(c, 7 * s, Paint()..color = colors[dots[i].index]);
    }
  }

  @override
  bool shouldRepaint(StatusRingPainter oldDelegate) =>
      !listEquals(dots, oldDelegate.dots) ||
      ring != oldDelegate.ring ||
      cutout != oldDelegate.cutout ||
      !listEquals(colors, oldDelegate.colors);
}
