// OMNIA: cores da interface.
//
// Paleta A, "azul institucional" (escolhida em 01/12/2026): menu lateral
// azul-marinho escuro, conteúdo claro e botões azuis. O tema escuro segue a
// mesma ideia com fundos mais escuros.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';

const String kOmniaFont = 'IBMPlexSans';

class OmniaPalette {
  const OmniaPalette({
    required this.bg,
    required this.rail,
    required this.railOn,
    required this.railText,
    required this.railTextOn,
    required this.railAccent,
    required this.railLine,
    required this.panel,
    required this.panel2,
    required this.line,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.off,
    required this.idle,
    required this.primaryText,
    required this.primarySoft,
    required this.focus,
  });

  /// Azul usado como texto (links, ações em texto, item selecionado).
  final Color primaryText;

  /// Fundo de item selecionado e de destaque leve.
  final Color primarySoft;

  /// Anel de foco do teclado (WCAG 2.4.7): 3:1 sobre fundo e cartão.
  final Color focus;

  /// Fundo da área de conteúdo.
  final Color bg;

  /// Menu lateral (escuro nos dois temas).
  final Color rail;

  /// Fundo do item ativo do menu.
  final Color railOn;

  /// Texto e ícones do menu.
  final Color railText;

  /// Texto e ícone do item ativo do menu.
  final Color railTextOn;

  /// Marca do item ativo e selos do menu.
  final Color railAccent;

  /// Divisórias dentro do menu.
  final Color railLine;

  final Color panel;
  final Color panel2;
  final Color line;
  final Color text;
  final Color muted;
  final Color primary;
  final Color onPrimary;
  final Color ok;
  final Color okSoft;
  final Color warn;
  final Color warnSoft;
  final Color off;
  final Color idle;

  static const OmniaPalette light = OmniaPalette(
    bg: Color(0xFFF4F6FA),
    rail: Color(0xFF13233D),
    railOn: Color(0xFF22385C),
    railText: Color(0xFFB9C4D6),
    railTextOn: Color(0xFFFFFFFF),
    railAccent: Color(0xFF4F8CFF),
    railLine: Color(0xFF22385C),
    panel: Color(0xFFFFFFFF),
    panel2: Color(0xFFF1F4F8),
    line: Color(0xFFE2E7EF),
    text: Color(0xFF101828),
    muted: Color(0xFF5B667A),
    primary: Color(0xFF1F5BD8),
    onPrimary: Color(0xFFFFFFFF),
    ok: Color(0xFF17803F),
    okSoft: Color(0xFFE3F3EA),
    warn: Color(0xFF9A6A00),
    warnSoft: Color(0xFFFBF1D6),
    off: Color(0xFFB3372F),
    idle: Color(0xFF8290A3),
    primaryText: Color(0xFF1F5BD8),
    primarySoft: Color(0xFFEAF1FE),
    focus: Color(0xFF1F5BD8),
  );

  static const OmniaPalette dark = OmniaPalette(
    bg: Color(0xFF0D1522),
    rail: Color(0xFF0A111C),
    railOn: Color(0xFF1A2A44),
    railText: Color(0xFF93A1B8),
    railTextOn: Color(0xFFFFFFFF),
    railAccent: Color(0xFF4F8CFF),
    railLine: Color(0xFF1A2A44),
    panel: Color(0xFF131D2D),
    panel2: Color(0xFF1A2638),
    line: Color(0xFF243349),
    text: Color(0xFFE6EBF2),
    muted: Color(0xFF93A1B8),
    primary: Color(0xFF2F6BDB),
    onPrimary: Color(0xFFFFFFFF),
    ok: Color(0xFF3CC47F),
    okSoft: Color(0xFF15352A),
    warn: Color(0xFFF2B33D),
    warnSoft: Color(0xFF3A2F12),
    off: Color(0xFFEF5B5B),
    idle: Color(0xFF66778F),
    primaryText: Color(0xFF7AA7FF),
    primarySoft: Color(0xFF1B2F52),
    focus: Color(0xFF7AA7FF),
  );

  static OmniaPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Medidas do OMNIA, iguais em todas as telas: espaços na escala
/// 4/8/12/16/24/32, dois cantos e uma escala curta de texto (IBM Plex Sans).
class OmniaUi {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;

  /// Cartões e janelas.
  static const double raio = 12;

  /// Botões, selos e linhas clicáveis.
  static const double raioPequeno = 8;

  /// Menor área clicável (WCAG 2.5.5).
  static const double alvoMinimo = 44;

  static TextStyle tituloPagina(OmniaPalette p) => TextStyle(
      fontSize: 20, fontWeight: FontWeight.w600, color: p.text, height: 1.25);
  static TextStyle titulo(OmniaPalette p) => TextStyle(
      fontSize: 15, fontWeight: FontWeight.w600, color: p.text, height: 1.3);
  static TextStyle corpo(OmniaPalette p) =>
      TextStyle(fontSize: 13.5, color: p.text, height: 1.4);
  static TextStyle apoio(OmniaPalette p) =>
      TextStyle(fontSize: 12.5, color: p.muted, height: 1.4);

  static BoxDecoration cartao(OmniaPalette p) => BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(raio),
        border: Border.all(color: p.line),
      );
}

/// Anel de foco visível do teclado (WCAG 2.4.7) por cima do estilo de um
/// botão. [lado] é a borda normal (a do botão contornado), sem foco.
ButtonStyle comFoco(ButtonStyle base, OmniaPalette p, {BorderSide? lado}) =>
    base.copyWith(
      side: MaterialStateProperty.resolveWith((estados) =>
          estados.contains(MaterialState.focused)
              ? BorderSide(color: p.focus, width: 2)
              : lado),
    );

/// Contraste entre duas cores pela fórmula do WCAG 2.x (1 a 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color dotColor(DotState s, OmniaPalette p) {
  switch (s) {
    case DotState.ok:
      return p.ok;
    case DotState.warn:
      return p.warn;
    case DotState.off:
      return p.off;
    case DotState.idle:
      return p.idle;
  }
}

/// Tema salvo -> modo. Quem nunca escolheu (vazio) fica no claro.
ThemeMode themeModeFromStored(String v) {
  switch (v) {
    case 'dark':
      return ThemeMode.dark;
    case 'system':
      return ThemeMode.system;
    default:
      return ThemeMode.light;
  }
}
