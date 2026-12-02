// OMNIA: a logo desenhada por OmniaLogoPainter. Sem variável, confere os
// pixels. Com OMNIA_LOGO=<raiz do repositório>, grava todos os ícones:
// Windows (.ico do app, do instalador e da bandeja), PNGs de res/ e os
// ícones do Android (comum, redondo e a camada da frente do adaptável).

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/widgets/logo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Área segura do ícone adaptável (66 de 108): o anel com os pontos cabe nela.
const double kEscalaAdaptavel = 0.8;

Future<ui.Image> _desenhar(int tamanho, OmniaLogoPainter p) async {
  final gravador = ui.PictureRecorder();
  p.paint(Canvas(gravador), Size(tamanho.toDouble(), tamanho.toDouble()));
  return gravador.endRecording().toImage(tamanho, tamanho);
}

Future<Uint8List> _png(int tamanho, OmniaLogoPainter p) async {
  final imagem = await _desenhar(tamanho, p);
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
  return dados!.buffer.asUint8List();
}

Future<Color> _pixel(ui.Image imagem, int x, int y) async {
  final d = (await imagem.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final i = (y * imagem.width + x) * 4;
  return Color.fromARGB(
      d.getUint8(i + 3), d.getUint8(i), d.getUint8(i + 1), d.getUint8(i + 2));
}

void main() {
  testWidgets('quadrado: canto vazio, miolo azul, ponto de cima branco',
      (t) async {
    await t.runAsync(() async {
      final i = await _desenhar(512, const OmniaLogoPainter());
      expect((await _pixel(i, 2, 2)).alpha, 0, reason: 'canto arredondado');
      expect(await _pixel(i, 256, 256), kOmniaCobalto, reason: 'miolo do anel');
      expect(await _pixel(i, 256, 108), Colors.white, reason: 'ponto de cima');
      expect(await _pixel(i, 256, 470), kOmniaCobalto, reason: 'fora do anel');
    });
  });

  testWidgets('sem fundo: vazado em volta dos pontos e no miolo', (t) async {
    await t.runAsync(() async {
      final i = await _desenhar(
          512,
          const OmniaLogoPainter(
              forma: FormaDaLogo.semFundo, escala: kEscalaAdaptavel));
      expect((await _pixel(i, 256, 256)).alpha, 0);
      // Anel (raio 148 × 0,8 = 118) à esquerda do centro: branco.
      expect(await _pixel(i, 256 - 118, 256), Colors.white);
      // Recorte entre o ponto de cima e o anel: vazado.
      final yRecorte =
          (256 - 118 * 1).round() + (44 * kEscalaAdaptavel).round() + 3;
      expect((await _pixel(i, 256 - 40, yRecorte)).alpha, lessThan(255));
    });
  });

  testWidgets('gera os ícones quando OMNIA_LOGO aponta para o repositório',
      (t) async {
    final raiz = Platform.environment['OMNIA_LOGO'];
    if (raiz == null || raiz.isEmpty) return;
    await t.runAsync(() async {
      void gravar(String caminho, List<int> bytes) =>
          File('$raiz/$caminho').writeAsBytesSync(bytes);

      // Windows: .ico com 16 a 256 px.
      final camadas = <img.Image>[];
      for (final n in [16, 24, 32, 48, 64, 128, 256]) {
        camadas.add(img.decodePng(await _png(n, const OmniaLogoPainter()))!);
      }
      // encodeIco grava cada frame como um tamanho do ícone.
      final primeira = camadas.first;
      for (final c in camadas.skip(1)) {
        primeira.addFrame(c);
      }
      final ico = img.encodeIco(primeira);
      for (final c in [
        'res/icon.ico',
        'res/tray-icon.ico',
        'flutter/windows/runner/resources/app_icon.ico',
      ]) {
        gravar(c, ico);
      }

      // PNGs de res/.
      for (final e in {
        'res/32x32.png': 32,
        'res/64x64.png': 64,
        'res/128x128.png': 128,
        'res/128x128@2x.png': 256,
        'res/icon.png': 1024,
        'res/mac-icon.png': 1024,
      }.entries) {
        gravar(e.key, await _png(e.value, const OmniaLogoPainter()));
      }

      // Android.
      const base = 'flutter/android/app/src/main/res';
      for (final e in {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      }.entries) {
        final dir = '$base/mipmap-${e.key}';
        gravar('$dir/ic_launcher.png',
            await _png(e.value, const OmniaLogoPainter()));
        gravar(
            '$dir/ic_launcher_round.png',
            await _png(
                e.value, const OmniaLogoPainter(forma: FormaDaLogo.redondo)));
        gravar(
            '$dir/ic_launcher_foreground.png',
            await _png(
                e.value * 108 ~/ 48,
                const OmniaLogoPainter(
                    forma: FormaDaLogo.semFundo, escala: kEscalaAdaptavel)));
      }
    });
  });
}
