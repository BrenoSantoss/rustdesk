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
  bool? serverOnline,
}) =>
    IntranetSnapshot(
      configured: configured,
      onLan: onLan,
      tunnelOpen: tunnelOpen,
      folderMapped: folderMapped,
      folderSupported: folderSupported,
      inNetwork: inNetwork,
      serverOnline: serverOnline,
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

    test('servidor desligado na internet: o cartão diz, sem palpite', () {
      final v = describeIntranet(snap(
          onLan: false,
          folderMapped: false,
          folderSupported: false,
          inNetwork: true,
          serverOnline: false));
      expect(v.headline, 'Servidor desligado ou sem internet');
      expect(v.tone, DotState.off);
      expect(v.dots, [DotState.off, DotState.idle, DotState.idle]);
      expect(v.checks[0].label, 'O servidor não responde pela internet');
      expect(v.checks[1].label, 'As pastas voltam quando ele ligar');
      expect(v.checks.map((c) => c.label),
          isNot(contains('Se você está na empresa, o servidor pode estar desligado')));
    });

    test('servidor ligado e você fora da empresa', () {
      final v = describeIntranet(snap(
          onLan: false,
          folderMapped: false,
          folderSupported: false,
          serverOnline: true));
      expect(v.headline, 'Fora da empresa');
      expect(v.dots, [DotState.ok, DotState.warn, DotState.idle]);
      expect(v.checks[0].label, 'Servidor ligado');
      expect(v.checks[1].label, 'Você está fora da empresa');
    });

    test('sem resposta da consulta: mantém o aviso de antes', () {
      final v = describeIntranet(
          snap(onLan: false, folderMapped: false, serverOnline: null));
      expect(v.checks[0].label,
          'Se você está na empresa, o servidor pode estar desligado');
    });

    test('Windows com servidor desligado continua oferecendo Conectar', () {
      final v = describeIntranet(
          snap(onLan: false, folderMapped: false, serverOnline: false));
      expect(v.headline, 'Servidor desligado ou sem internet');
      expect(v.primaryAction, IntranetAction.connectFolder);
    });
  });

  group('onlineNoEvento', () {
    test('lê o resultado da consulta de online', () {
      final evt = {'onlines': '111,528128463', 'offlines': '999'};
      expect(onlineNoEvento(evt, '528128463'), isTrue);
      expect(onlineNoEvento(evt, '999'), isFalse);
    });
    test('ID que não veio na resposta é desconhecido', () {
      expect(onlineNoEvento({'onlines': '111', 'offlines': ''}, '528128463'),
          isNull);
      expect(onlineNoEvento({'name': 'callback_query_onlines'}, '1'), isNull);
    });
    test('ID com espaços confere igual', () {
      expect(onlineNoEvento({'onlines': '', 'offlines': '528128463'},
              '528 128 463'),
          isFalse);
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
