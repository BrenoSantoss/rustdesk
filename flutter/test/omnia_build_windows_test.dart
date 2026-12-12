// OMNIA: no build do Windows o Flutter é instalado pelo script do OMNIA, que
// confere o SHA-256 e para com erro claro. O subosito/flutter-action não para
// em erro e, desde 11/12/2026, "instalava" sem baixar nada.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:yaml/yaml.dart';

void main() {
  final wf = loadYaml(
          File('../.github/workflows/flutter-build.yml').readAsStringSync())
      as YamlMap;
  final passos = (((wf['jobs'] as YamlMap)['build-for-windows-flutter']
          as YamlMap)['steps'] as YamlList)
      .cast<YamlMap>()
      .toList();

  test('o Flutter do Windows vem do script do OMNIA, com o id de antes', () {
    final instala = passos.firstWhere((p) => p['name'] == 'Install flutter');
    expect(instala['id'], 'flutter');
    expect(instala['uses'], isNull);
    expect('${instala['run']}', contains('omnia-instalar-flutter.ps1'));
    expect('${instala['run']}', contains('-Versao'));
  });

  test('nenhum passo do Windows usa o subosito/flutter-action', () {
    for (final p in passos) {
      expect('${p['uses'] ?? ''}', isNot(contains('subosito/flutter-action')),
          reason: '${p['name']}');
    }
  });

  test('o script de instalação existe', () {
    expect(File('../.github/scripts/omnia-instalar-flutter.ps1').existsSync(),
        isTrue);
  });
}
