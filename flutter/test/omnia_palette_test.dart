import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('paleta clara (4) com os valores do projeto', () {
    const p = OmniaPalette.light;
    expect(p.bg, const Color(0xFFF5F7FA));
    expect(p.text, const Color(0xFF0B1F3A));
    expect(p.primary, const Color(0xFF0B1F3A));
    expect(p.onPrimary, const Color(0xFFFFFFFF));
    expect(p.gold, const Color(0xFFC9A227));
    expect(p.ok, const Color(0xFF17803F));
  });

  test('paleta escura (3) com os valores do projeto', () {
    const p = OmniaPalette.dark;
    expect(p.bg, const Color(0xFF0E1A2B));
    expect(p.text, const Color(0xFFE7ECF3));
    expect(p.primary, const Color(0xFFC9A227));
    expect(p.onPrimary, const Color(0xFF0B1F3A));
    expect(p.gold, const Color(0xFFC9A227));
    expect(p.ok, const Color(0xFF3CC47F));
  });

  test('contraste de branco com preto é 21', () {
    final r = contrastRatio(const Color(0xFFFFFFFF), const Color(0xFF000000));
    expect(r, inInclusiveRange(20.9, 21.1));
  });

  for (final entry in {
    'clara': OmniaPalette.light,
    'escura': OmniaPalette.dark,
  }.entries) {
    test('textos legíveis na paleta ${entry.key}', () {
      final p = entry.value;
      expect(contrastRatio(p.text, p.bg), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.muted, p.panel), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.onPrimary, p.primary), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.ok, p.panel), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.warn, p.panel), greaterThanOrEqualTo(4.5));
    });
  }

  test('themeModeFromStored: vazio ou desconhecido vira claro', () {
    expect(themeModeFromStored('light'), ThemeMode.light);
    expect(themeModeFromStored('dark'), ThemeMode.dark);
    expect(themeModeFromStored('system'), ThemeMode.system);
    expect(themeModeFromStored(''), ThemeMode.light);
    expect(themeModeFromStored('xyz'), ThemeMode.light);
  });

  test('dotColor usa a cor da paleta', () {
    expect(dotColor(DotState.ok, OmniaPalette.light), OmniaPalette.light.ok);
    expect(dotColor(DotState.idle, OmniaPalette.dark), OmniaPalette.dark.idle);
  });
}
