import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('paleta clara (ardósia e cobalto) com os valores escolhidos', () {
    const p = OmniaPalette.light;
    expect(p.bg, const Color(0xFFF6F7F9));
    expect(p.rail, const Color(0xFFEEF1F5));
    expect(p.railOn, const Color(0xFFE1E8F7));
    expect(p.railAccent, const Color(0xFF2457D6));
    expect(p.text, const Color(0xFF101828));
    expect(p.primary, const Color(0xFF2457D6));
    expect(p.onPrimary, const Color(0xFFFFFFFF));
    expect(p.ok, const Color(0xFF15803D));
  });

  test('paleta escura (ardósia e cobalto) com os valores escolhidos', () {
    const p = OmniaPalette.dark;
    expect(p.bg, const Color(0xFF0E1116));
    expect(p.rail, const Color(0xFF0A0C10));
    expect(p.text, const Color(0xFFE6E9EE));
    expect(p.primary, const Color(0xFF3567E0));
    expect(p.onPrimary, const Color(0xFFFFFFFF));
    expect(p.ok, const Color(0xFF3FBF7F));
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

    test('WCAG 2.2 AA completo na paleta ${entry.key}', () {
      final p = entry.value;
      // Texto de apoio também aparece direto no fundo da página.
      expect(contrastRatio(p.muted, p.bg), greaterThanOrEqualTo(4.5));
      // Erro e azul usados como texto (mensagens e links).
      expect(contrastRatio(p.off, p.panel), greaterThanOrEqualTo(4.5));
      // No escuro nenhum azul serve ao mesmo tempo para botão com texto
      // branco e para texto sobre o cartão: por isso existe primaryText.
      expect(contrastRatio(p.primaryText, p.panel), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.primaryText, p.bg), greaterThanOrEqualTo(4.5));
      // Selecionado: texto azul e texto normal sobre o fundo azul claro.
      expect(contrastRatio(p.primaryText, p.primarySoft), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.text, p.primarySoft), greaterThanOrEqualTo(4.5));
      // Elementos gráficos (pontos de situação, anel de foco): 3:1.
      expect(contrastRatio(p.idle, p.panel), greaterThanOrEqualTo(3));
      expect(contrastRatio(p.focus, p.panel), greaterThanOrEqualTo(3));
      expect(contrastRatio(p.focus, p.bg), greaterThanOrEqualTo(3));
    });

    test('menu lateral legível na paleta ${entry.key}', () {
      final p = entry.value;
      expect(contrastRatio(p.railText, p.rail), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.railTextOn, p.railOn), greaterThanOrEqualTo(4.5));
      // Marca do item ativo e selos: elemento gráfico, mínimo 3:1.
      expect(contrastRatio(p.railAccent, p.rail), greaterThanOrEqualTo(3));
      // Botão azul tem que se destacar do cartão branco/escuro.
      expect(contrastRatio(p.primary, p.panel), greaterThanOrEqualTo(3));
    });
  }

  test('espaços na escala 4/8/12/16/24/32 e cantos consistentes', () {
    expect([OmniaUi.s1, OmniaUi.s2, OmniaUi.s3, OmniaUi.s4, OmniaUi.s5, OmniaUi.s6],
        [4, 8, 12, 16, 24, 32]);
    expect(OmniaUi.raio, 12);
    expect(OmniaUi.raioPequeno, 8);
    // Alvo de toque e de clique: 44 px no mínimo (WCAG 2.5.5).
    expect(OmniaUi.alvoMinimo, greaterThanOrEqualTo(44));
  });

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
