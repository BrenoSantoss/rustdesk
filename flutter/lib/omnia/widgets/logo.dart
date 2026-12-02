// OMNIA: a logo. O anel do OMNIA com três pontos (os computadores da rede
// ligados), em branco sobre azul cobalto. É o mesmo desenho do indicador do
// Início; daqui saem o ícone do Windows, do instalador e do Android
// (test/omnia_logo_test.dart gera os arquivos).
//
// Proporções numa tela de 512: cantos 112, anel com raio 148 e traço 51,
// pontos com raio 44 e um recorte de 7,5 na cor do fundo.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/palette.dart';

export 'package:flutter_hbb/omnia/palette.dart'
    show kOmniaCobalto, kOmniaBranco;

enum FormaDaLogo {
  /// Quadrado de cantos arredondados (Windows, ícone comum do Android).
  quadrado,

  /// Círculo (ícone redondo do Android).
  redondo,

  /// Só o anel, sem fundo (camada da frente do ícone adaptável do Android).
  semFundo,
}

class OmniaLogoPainter extends CustomPainter {
  const OmniaLogoPainter({
    this.fundo = kOmniaCobalto,
    this.marca = kOmniaBranco,
    this.forma = FormaDaLogo.quadrado,
    this.escala = 1,
  });

  final Color fundo;
  final Color marca;
  final FormaDaLogo forma;

  /// Tamanho do anel em relação à tela (o ícone adaptável usa menos de 1,
  /// para caber na área segura).
  final double escala;

  static const List<double> _angulos = [-90, 30, 150];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 512;
    final centro = Offset(size.width / 2, size.height / 2);
    final area = Offset.zero & size;
    canvas.saveLayer(area, Paint());
    switch (forma) {
      case FormaDaLogo.quadrado:
        canvas.drawRRect(
            RRect.fromRectAndRadius(area, Radius.circular(112 * s)),
            Paint()..color = fundo);
      case FormaDaLogo.redondo:
        canvas.drawCircle(centro, 256 * s, Paint()..color = fundo);
      case FormaDaLogo.semFundo:
        break;
    }
    final k = s * escala;
    canvas.drawCircle(
      centro,
      148 * k,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 51 * k
        ..color = marca,
    );
    for (final graus in _angulos) {
      final a = graus * math.pi / 180;
      final p = centro + Offset(math.cos(a), math.sin(a)) * (148 * k);
      // Recorte em volta do ponto: na cor do fundo ou, sem fundo, vazado.
      canvas.drawCircle(
        p,
        (44 + 7.5) * k,
        Paint()
          ..isAntiAlias = true
          ..color = fundo
          ..blendMode = forma == FormaDaLogo.semFundo
              ? BlendMode.clear
              : BlendMode.srcOver,
      );
      canvas.drawCircle(p, 44 * k, Paint()..color = marca);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OmniaLogoPainter old) =>
      old.fundo != fundo ||
      old.marca != marca ||
      old.forma != forma ||
      old.escala != escala;
}

/// A logo como widget (ex.: na tela Sobre).
class OmniaLogo extends StatelessWidget {
  const OmniaLogo({super.key, this.tamanho = 48});

  final double tamanho;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamanho,
        height: tamanho,
        child: const CustomPaint(painter: OmniaLogoPainter()),
      );
}
