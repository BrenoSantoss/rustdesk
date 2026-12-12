// OMNIA: o build do Android assina com a chave fixa quando ela está nos
// segredos do GitHub e publica o APK com o nome de sempre
// (OMNIA-<versão>-<arquitetura>.apk). Sem a chave fixa, cada build saía com
// uma chave de teste nova e o celular recusava a atualização.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:yaml/yaml.dart';

void main() {
  final wf = loadYaml(
          File('../.github/workflows/flutter-build.yml').readAsStringSync())
      as YamlMap;

  List<YamlMap> passos(String job) =>
      ((wf['jobs'] as YamlMap)[job]['steps'] as YamlList)
          .cast<YamlMap>()
          .toList();

  for (final job in [
    'build-rustdesk-android',
    'build-rustdesk-android-universal'
  ]) {
    group(job, () {
      test('depois de assinar, o APK vai para o nome de sempre e é conferido',
          () {
        final ps = passos(job);
        final assina = ps.indexWhere((p) => p['name'] == 'Sign app APK');
        expect(assina, greaterThanOrEqualTo(0));
        final confere = ps.indexWhere(
            (p) => '${p['run'] ?? ''}'.contains('omnia-apk-assinado.sh'));
        expect(confere, greaterThan(assina));
        expect(ps[confere]['if'], ps[assina]['if']);
      });

      test('o APK assinado sai com o mesmo nome do não assinado', () {
        final ps = passos(job);
        String arquivos(String nome) =>
            '${(ps.firstWhere((p) => p['name'] == nome)['with'] as YamlMap)['files']}'
                .trim();
        final assinado = arquivos('Publish signed apk package');
        expect(assinado, arquivos('Publish unsigned apk package'));
        final confere = ps.firstWhere(
            (p) => '${p['run'] ?? ''}'.contains('omnia-apk-assinado.sh'));
        expect('${confere['run']}', contains('"$assinado"'));
      });

      test('nada publica o arquivo -signed.apk do assinador', () {
        for (final p in passos(job)) {
          final w = p['with'];
          if (w is YamlMap) {
            expect('${w['files'] ?? ''} ${w['path'] ?? ''}',
                isNot(contains('signedReleaseFile')),
                reason: '${p['name']}');
          }
        }
      });
    });
  }
}
