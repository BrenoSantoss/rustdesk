import 'dart:math';

import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> estadoNaRede({String nivel = 'master', String? usuarioConvite = 'joao'}) => {
      'registrado': true,
      'rede': {'id': 'r1', 'nome': 'GS'},
      'membro': {'usuario': 'breno', 'nome': 'Breno', 'nivel': nivel},
      'compartilha_pastas': false,
      'convites': [
        {
          'id': 'c1',
          'rede_nome': 'GS',
          'convidado_por': 'Breno',
          'usuario': usuarioConvite,
          'compartilha_pastas': false,
          'expira_em': '2026-12-08T10:00:00+00:00',
        }
      ],
    };

Map<String, dynamic> painelJson() => {
      'rede': {'id': 'r1', 'nome': 'GS'},
      'eu': {'id': 'm1', 'usuario': 'breno', 'nome': 'Breno'},
      'membros': [
        {'id': 'm1', 'usuario': 'breno', 'nome': 'Breno', 'nivel': 'master', 'ativo': true},
        {'id': 'm2', 'usuario': 'joao', 'nome': 'João', 'nivel': 'usuario', 'ativo': true},
      ],
      'dispositivos': [
        {
          'id': 'd1',
          'rustdesk_id': '111',
          'apelido': '',
          'nome_original': 'svc-servidor',
          'tipo': 'windows',
          'membro_id': null,
          'membro_usuario': null,
          'compartilha_pastas': true,
          'visto_em': '2026-12-01T13:00:00+00:00',
        },
        {
          'id': 'd2',
          'rustdesk_id': '222',
          'apelido': 'Recepção',
          'nome_original': 'PC-01',
          'tipo': 'windows',
          'membro_id': 'm2',
          'membro_usuario': 'joao',
          'compartilha_pastas': false,
          'visto_em': null,
        },
      ],
      'convites': [
        {
          'id': 'c9',
          'rustdesk_id_destino': '123',
          'membro_id': null,
          'usuario': null,
          'compartilha_pastas': false,
          'situacao': 'pendente',
          'criado_em': '2026-12-01T12:00:00+00:00',
          'expira_em': '2026-12-08T12:00:00+00:00',
          'destino_registrado': false,
        }
      ],
    };

void main() {
  group('EstadoAparelho', () {
    test('não registrado', () {
      final e = EstadoAparelho.fromJson({'registrado': false});
      expect(e.registrado, isFalse);
      expect(e.naRede, isFalse);
      expect(e.convites, isEmpty);
    });

    test('na rede como master, com convite', () {
      final e = EstadoAparelho.fromJson(estadoNaRede());
      expect(e.naRede, isTrue);
      expect(e.souMaster, isTrue);
      expect(e.redeId, 'r1');
      expect(e.redeNome, 'GS');
      expect(e.usuario, 'breno');
      expect(e.convites.first.usuario, 'joao');
      expect(e.convites.first.convidadoPor, 'Breno');
    });

    test('convite sem pessoa tem usuario null', () {
      final e = EstadoAparelho.fromJson(estadoNaRede(usuarioConvite: null));
      expect(e.convites.first.usuario, isNull);
    });

    test('usuário comum não é master', () {
      expect(EstadoAparelho.fromJson(estadoNaRede(nivel: 'usuario')).souMaster, isFalse);
    });
  });

  group('Painel', () {
    final p = Painel.fromJson(painelJson());

    test('Painel: convite de destino não registrado', () {
      expect(p.pendentePara('123')!.destinoRegistrado, isFalse);
      expect(p.pendentePara('999'), isNull);
    });

    test('servidorDasPastas é quem compartilha', () {
      expect(p.servidorDasPastas!.rustdeskId, '111');
      final semServidor = painelJson();
      (semServidor['dispositivos'] as List).first['compartilha_pastas'] = false;
      expect(Painel.fromJson(semServidor).servidorDasPastas, isNull);
    });

    test('noId acha o dispositivo da rede', () {
      expect(p.noId('222')!.membroUsuario, 'joao');
      expect(p.noId('333'), isNull);
    });

    test('nomeMostrado: apelido, nome original ou ID', () {
      expect(p.noId('222')!.nomeMostrado, 'Recepção');
      expect(p.noId('111')!.nomeMostrado, 'svc-servidor');
      final semNome = painelJson();
      (semNome['dispositivos'] as List).first['nome_original'] = '';
      expect(Painel.fromJson(semNome).noId('111')!.nomeMostrado, '111');
    });

    test('datas viram hora local', () {
      expect(p.noId('111')!.vistoEm!.isUtc, isFalse);
      expect(p.noId('222')!.vistoEm, isNull);
    });
  });

  group('regras', () {
    test('validarUsuario', () {
      expect(validarUsuario('ana.recepcao'), isNull);
      expect(validarUsuario(normalizarUsuario('Ana Maria')), contains('espaço'));
      expect(validarUsuario('jo'), contains('3'));
      expect(validarUsuario('joão'), contains('letras sem acento'));
      expect(normalizarUsuario('  Ana.Recepcao '), 'ana.recepcao');
    });

    test('validarNomeRede', () {
      expect(validarNomeRede('G'), isNotNull);
      expect(validarNomeRede(' GS '), isNull);
    });

    test('problemasSenha', () {
      expect(problemasSenha('Omnia2026', 'Omnia2026'), isEmpty);
      expect(problemasSenha('omnia2026', 'omnia2026'),
          contains('A senha precisa de uma letra maiúscula'));
      expect(problemasSenha('Omnia2026', 'Omnia2027'),
          contains('As duas senhas não são iguais'));
    });

    test('emailSintetico', () {
      expect(emailSintetico('ana', 'r1'), 'ana@r1.omnia.invalid');
    });

    test('gerarToken', () {
      final a = gerarToken();
      final b = gerarToken();
      expect(a.length, 43);
      expect(RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(a), isTrue);
      expect(a, isNot(b));
      expect(gerarToken(Random(1)), gerarToken(Random(1)));
    });

    test('situacaoConvidar', () {
      final p = Painel.fromJson(painelJson());
      expect(situacaoConvidar(p, '555', '555'), SituacaoConvidar.souEu);
      expect(situacaoConvidar(p, '222', '555'), SituacaoConvidar.naRede);
      expect(situacaoConvidar(p, '123', '555'), SituacaoConvidar.pendente);
      expect(situacaoConvidar(p, '777', '555'), SituacaoConvidar.podeConvidar);
    });

    test('mensagemErro', () {
      expect(mensagemErro('convite_pendente'),
          'Este computador já tem um convite esperando resposta.');
      expect(mensagemErro('xyz'), endsWith('(xyz). Tente de novo.'));
      for (final c in [
        'token_invalido', 'aparelho_nao_registrado', 'convite_invalido',
        'convite_expirado', 'pastas_em_outro', 'nao_autorizado', 'ja_na_rede',
        'membro_invalido', 'id_invalido', 'dispositivo_invalido',
        'nao_pode_mudar_master', 'rede_ja_existe', 'usuario_existe',
        'nao_pode_desativar_master', 'senha_fraca', 'usuario_invalido',
        'nome_rede_invalido', 'nome_invalido', 'nivel_invalido',
        'email_recusado', 'erro_auth', 'acao_invalida', 'metodo_invalido',
        'erro_interno', 'sem_contato', 'sessao_expirada', 'usuario_ou_senha',
        'ja_registrado',
      ]) {
        expect(mensagemErro(c), isNot(contains('Tente de novo.')),
            reason: 'código sem tradução: $c');
      }
    });
  });
}
