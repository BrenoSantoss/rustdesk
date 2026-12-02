import 'dart:async';
import 'dart:io';

import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_test/flutter_test.dart';

IntranetSnapshot snap({
  bool configured = true,
  bool onLan = true,
  bool tunnelOpen = false,
  bool folderMapped = true,
  bool folderSupported = true,
  bool inNetwork = false,
}) =>
    IntranetSnapshot(
      configured: configured,
      onLan: onLan,
      tunnelOpen: tunnelOpen,
      folderMapped: folderMapped,
      folderSupported: folderSupported,
      inNetwork: inNetwork,
    );

void main() {
  group('normalizeShares', () {
    test('vazio vira só Documentos', () {
      expect(normalizeShares(''), 'Documentos=A:');
    });
    test('padrão antigo com Fortes vira só Documentos', () {
      expect(normalizeShares('Documentos=A:;Fortes=F:'), 'Documentos=A:');
    });
    test('lista personalizada fica como está', () {
      expect(
          normalizeShares('Documentos=A:;Outra=O:'), 'Documentos=A:;Outra=O:');
    });
    test('espaços nas pontas saem', () {
      expect(normalizeShares(' Documentos=A: '), 'Documentos=A:');
    });
  });

  group('describeIntranet', () {
    test('não configurado mostra só Configurar', () {
      final v = describeIntranet(snap(configured: false));
      expect(v.dots, [DotState.idle, DotState.idle, DotState.idle]);
      expect(v.headline, 'Servidor não configurado');
      expect(v.primaryAction, IntranetAction.configure);
      expect(v.checks.single.label,
          'Informe o ID e o IP do servidor em Configurar');
    });

    test('na rede, sem servidor das pastas marcado: espera, sem Configurar',
        () {
      final v = describeIntranet(snap(configured: false, inNetwork: true));
      expect(v.headline, 'Aguardando o servidor das pastas');
      expect(v.primaryAction, IntranetAction.none);
      expect(v.checks.single.label,
          'O master marca qual computador compartilha as pastas');
    });

    test('na empresa com pasta', () {
      final v = describeIntranet(snap());
      expect(v.dots, [DotState.ok, DotState.ok, DotState.ok]);
      expect(v.headline, 'Conectado pela rede da empresa');
      expect(v.tone, DotState.ok);
      expect(v.primaryAction, IntranetAction.openFolder);
      expect(v.checks.map((c) => c.label).toList(), [
        'Servidor ligado',
        'Você está na empresa',
        'Pastas da rede conectadas',
      ]);
    });

    test('na empresa sem pasta', () {
      final v = describeIntranet(snap(folderMapped: false));
      expect(v.dots[2], DotState.warn);
      expect(v.checks[2].label, 'Pastas da rede não conectadas');
      expect(v.primaryAction, IntranetAction.connectFolder);
    });

    test('fora da empresa, pela intranet: sem falar em túnel', () {
      final v = describeIntranet(snap(onLan: false, tunnelOpen: true));
      expect(v.headline, 'Conectado à empresa pela intranet');
      expect(v.dots, [DotState.ok, DotState.ok, DotState.ok]);
      expect(v.checks[1].label, 'Fora da empresa, pela intranet OMNIA');
      expect(
          [v.headline, ...v.checks.map((c) => c.label)]
              .any((t) => t.toLowerCase().contains('túnel')),
          isFalse);
    });

    test('fora sem túnel avisa que o servidor pode estar desligado', () {
      final v = describeIntranet(
          snap(onLan: false, tunnelOpen: false, folderMapped: false));
      expect(v.headline, 'Fora da empresa');
      expect(v.tone, DotState.warn);
      expect(v.dots, [DotState.idle, DotState.warn, DotState.idle]);
      expect(v.primaryAction, IntranetAction.connectFolder);
      expect(v.checks.map((c) => c.label),
          contains('Se você está na empresa, o servidor pode estar desligado'));
    });

    test('Android sem unidades de rede', () {
      final v =
          describeIntranet(snap(folderSupported: false, folderMapped: false));
      expect(v.dots[2], DotState.idle);
      expect(v.checks[2].label, 'Pastas pelo botão Arquivos do servidor');
      expect(v.primaryAction, IntranetAction.none);
    });
  });

  test('snapshot com folder timeout conta como não conectada', () async {
    final never = Completer<bool>().future;
    final r =
        await folderCheckWithTimeout(never, const Duration(milliseconds: 50));
    expect(r, isFalse);
  });

  test('timeout mantém a última situação conhecida (pasta lenta pelo túnel)',
      () async {
    final never = Completer<bool>().future;
    final r = await folderCheckWithTimeout(
        never, const Duration(milliseconds: 50),
        previous: true);
    expect(r, isTrue);
  });

  test(
      'conferência que dá erro (unidade de rede perdida, errno 53) conta '
      'como não conectada, mesmo que antes estivesse', () async {
    final r = await folderCheckWithTimeout(
        Future<bool>.error(const FileSystemException(
            'Exists failed', 'Z:\\', OSError('caminho não encontrado', 53))),
        const Duration(seconds: 1),
        previous: true);
    expect(r, isFalse);
  });

  test('resposta real vale mais que a situação anterior', () async {
    final r = await folderCheckWithTimeout(
        Future.value(false), const Duration(seconds: 1),
        previous: true);
    expect(r, isFalse);
  });
}
