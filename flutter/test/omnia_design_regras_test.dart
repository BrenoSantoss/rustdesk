// OMNIA: o checklist do design system (docs/design/omnia-design-system.md)
// conferido sozinho sobre o código de flutter/lib/omnia.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<File> _arquivos() => Directory('lib/omnia')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

/// Linhas (arquivo:linha: texto) que casam com [padrao].
List<String> _achados(RegExp padrao, {bool Function(File f)? fora}) {
  final r = <String>[];
  for (final f in _arquivos()) {
    if (fora != null && fora(f)) continue;
    final linhas = f.readAsLinesSync();
    for (var i = 0; i < linhas.length; i++) {
      if (padrao.hasMatch(linhas[i])) {
        r.add('${f.path}:${i + 1}: ${linhas[i].trim()}');
      }
    }
  }
  return r;
}

void main() {
  test('nenhum texto abaixo de 12 px', () {
    expect(
        _achados(RegExp(r'fontSize:\s*(?:[0-9]|1[01])(?:\.\d+)?\b')), isEmpty);
  });

  test('nenhuma cor crua fora de palette.dart', () {
    expect(
        _achados(RegExp(r'Color\(0x|Colors\.(?!transparent)'),
            fora: (f) => f.path.replaceAll('\\', '/').endsWith('palette.dart')),
        isEmpty);
  });

  test('nenhuma tela credita o RustDesk (pedido do Breno)', () {
    final r = <String>[];
    for (final pasta in ['lib/mobile', 'lib/desktop']) {
      for (final f in Directory(pasta)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
        final linhas = f.readAsLinesSync();
        for (var i = 0; i < linhas.length; i++) {
          if (linhas[i].contains('loadPowered(')) {
            r.add('${f.path}:${i + 1}: ${linhas[i].trim()}');
          }
        }
      }
    }
    expect(r, isEmpty);
  });

  // O fundo pintado com Ink fica onde o campo estava quando o cartão de cima
  // muda de altura (a lista não repinta o Material de baixo). No celular
  // aparecia uma caixa cinza por cima de "Acessar outro computador".
  test('o Início do celular não pinta fundo com Ink', () {
    final linhas =
        File('lib/mobile/pages/connection_page.dart').readAsLinesSync();
    final r = <String>[];
    for (var i = 0; i < linhas.length; i++) {
      if (RegExp(r'\bInk\(').hasMatch(linhas[i])) {
        r.add('connection_page.dart:${i + 1}: ${linhas[i].trim()}');
      }
    }
    expect(r, isEmpty);
  });

  test('o checklist acha o que deve achar (conferência do próprio teste)', () {
    expect(
        RegExp(r'fontSize:\s*(?:[0-9]|1[01])(?:\.\d+)?\b')
            .hasMatch('fontSize: 11,'),
        isTrue);
    expect(
        RegExp(r'fontSize:\s*(?:[0-9]|1[01])(?:\.\d+)?\b')
            .hasMatch('fontSize: 12.5,'),
        isFalse);
    expect(
        RegExp(r'Color\(0x|Colors\.(?!transparent)')
            .hasMatch('Colors.transparent'),
        isFalse);
  });
}
