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
  });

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
    idle: Color(0xFFA4AFBD),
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
    idle: Color(0xFF4A5B75),
  );

  static OmniaPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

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
