// OMNIA: cores da interface.
//
// Paleta "ardósia e cobalto" (02/12/2026, evolução da A azul institucional):
// superfícies neutras, um azul só de destaque, contraste WCAG 2.2 AA testado
// em test/omnia_palette_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';

const String kOmniaFont = 'IBMPlexSans';

/// Azul cobalto da marca: botão cheio no claro e fundo da logo.
const Color kOmniaCobalto = Color(0xFF2457D6);

/// Branco da marca (anel da logo, texto sobre o cobalto).
const Color kOmniaBranco = Color(0xFFFFFFFF);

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

  // Paleta "ardósia e cobalto" (02/12/2026): superfícies neutras em cinza
  // ardósia, um único azul cobalto de destaque. No claro o menu também é
  // claro; no escuro, grafite.
  static const OmniaPalette light = OmniaPalette(
    bg: Color(0xFFF6F7F9),
    rail: Color(0xFFEEF1F5),
    railOn: Color(0xFFE1E8F7),
    railText: Color(0xFF475467),
    railTextOn: Color(0xFF101828),
    railAccent: Color(0xFF2457D6),
    railLine: Color(0xFFDDE2E9),
    panel: Color(0xFFFFFFFF),
    panel2: Color(0xFFF2F4F7),
    line: Color(0xFFE4E7EC),
    text: Color(0xFF101828),
    muted: Color(0xFF536175),
    primary: Color(0xFF2457D6),
    onPrimary: Color(0xFFFFFFFF),
    ok: Color(0xFF15803D),
    okSoft: Color(0xFFE6F4EC),
    warn: Color(0xFF946200),
    warnSoft: Color(0xFFFBF3DC),
    off: Color(0xFFB42318),
    idle: Color(0xFF868FA0),
    primaryText: Color(0xFF2457D6),
    primarySoft: Color(0xFFEBF0FC),
    focus: Color(0xFF2457D6),
  );

  static const OmniaPalette dark = OmniaPalette(
    bg: Color(0xFF0E1116),
    rail: Color(0xFF0A0C10),
    railOn: Color(0xFF1A2030),
    railText: Color(0xFF98A2B3),
    railTextOn: Color(0xFFFFFFFF),
    railAccent: Color(0xFF6E9BFF),
    railLine: Color(0xFF1A2030),
    panel: Color(0xFF151A22),
    panel2: Color(0xFF1C222C),
    line: Color(0xFF272F3B),
    text: Color(0xFFE6E9EE),
    muted: Color(0xFF98A2B3),
    primary: Color(0xFF3567E0),
    onPrimary: Color(0xFFFFFFFF),
    ok: Color(0xFF3FBF7F),
    okSoft: Color(0xFF12301F),
    warn: Color(0xFFE9B949),
    warnSoft: Color(0xFF33290F),
    off: Color(0xFFF06A6A),
    idle: Color(0xFF6B7686),
    primaryText: Color(0xFF8AB0FF),
    primarySoft: Color(0xFF1B2A47),
    focus: Color(0xFF8AB0FF),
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
