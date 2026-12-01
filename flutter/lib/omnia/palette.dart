// OMNIA: cores da interface.
//
// Paleta 4 (clara, marinho e dourado) é o tema padrão; a paleta 3
// (marinho e dourado escuro) é o tema escuro. Os valores vêm do projeto
// docs/superpowers/specs/2026-11-30-omnia-rede-e-interface-design.md.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';

const String kOmniaFont = 'IBMPlexSans';

class OmniaPalette {
  const OmniaPalette({
    required this.bg,
    required this.rail,
    required this.railOn,
    required this.panel,
    required this.panel2,
    required this.line,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.gold,
    required this.driveText,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.off,
    required this.idle,
  });

  final Color bg;
  final Color rail;
  final Color railOn;
  final Color panel;
  final Color panel2;
  final Color line;
  final Color text;
  final Color muted;
  final Color primary;
  final Color onPrimary;
  final Color gold;
  final Color driveText;
  final Color ok;
  final Color okSoft;
  final Color warn;
  final Color warnSoft;
  final Color off;
  final Color idle;

  static const OmniaPalette light = OmniaPalette(
    bg: Color(0xFFF5F7FA),
    rail: Color(0xFFFFFFFF),
    railOn: Color(0xFFEEF2F7),
    panel: Color(0xFFFFFFFF),
    panel2: Color(0xFFF3F5F9),
    line: Color(0xFFE1E6EE),
    text: Color(0xFF0B1F3A),
    muted: Color(0xFF5E6B7E),
    primary: Color(0xFF0B1F3A),
    onPrimary: Color(0xFFFFFFFF),
    gold: Color(0xFFC9A227),
    driveText: Color(0xFFE0BD4F),
    ok: Color(0xFF17803F),
    okSoft: Color(0xFFE3F3EA),
    warn: Color(0xFF9A6A00),
    warnSoft: Color(0xFFFBF1D6),
    off: Color(0xFFB3372F),
    idle: Color(0xFFA4AFBD),
  );

  static const OmniaPalette dark = OmniaPalette(
    bg: Color(0xFF0E1A2B),
    rail: Color(0xFF0A1422),
    railOn: Color(0xFF16263D),
    panel: Color(0xFF132338),
    panel2: Color(0xFF1A2D46),
    line: Color(0xFF243A57),
    text: Color(0xFFE7ECF3),
    muted: Color(0xFF8D9CB3),
    primary: Color(0xFFC9A227),
    onPrimary: Color(0xFF0B1F3A),
    gold: Color(0xFFC9A227),
    driveText: Color(0xFFD9B64A),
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
