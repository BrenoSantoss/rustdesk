import 'dart:convert';

import 'package:flutter_hbb/omnia/access_password_rules.dart';
import 'package:flutter_hbb/omnia/rede/api.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const sessao =
    SessaoMaster(accessToken: 'acesso', refreshToken: 'r', expiraEm: null);

DispositivoRede pc(String id, {bool acesso = true, bool servico = true}) =>
    DispositivoRede(
      id: 'd-$id',
      rustdeskId: id,
      apelido: '',
      nomeOriginal: 'PC-$id',
      tipo: 'windows',
      membroId: null,
      membroUsuario: null,
      compartilhaPastas: false,
      vistoEm: null,
      acessoMaster: acesso,
      servicoAtivo: servico,
    );

class FakeApi extends OmniaRedeApi {
  FakeApi() : super(url: 'https://x', anonKey: 'y');

  EstadoAparelho estado = const EstadoAparelho(
      registrado: true,
      redeId: 'r1',
      redeNome: 'GS',
      usuario: 'joao',
      nivel: 'usuario');
  final informados = <({String? senha, bool servico})>[];
  Object? erroInformar;
  Painel painelResposta = const Painel(
      redeId: 'r1',
      redeNome: 'GS',
      euId: 'm1',
      membros: [],
      dispositivos: [],
      convites: []);
  final senhasPedidas = <String>[];

  @override
  Future<String> registrar(
          {required String token,
          required String rustdeskId,
          required String nome,
          required String tipo}) async =>
      'ok';

  @override
  Future<EstadoAparelho> meuEstado(
          {required String token, required String rustdeskId}) async =>
      estado;

  @override
  Future<void> informarAcesso(
      {required String token,
      required String rustdeskId,
      String? senha,
      required bool servico}) async {
    final e = erroInformar;
    if (e != null) {
      erroInformar = null;
      throw e;
    }
    informados.add((senha: senha, servico: servico));
  }

  @override
  Future<SessaoMaster> entrar(
          {required String usuario,
          required String senha,
          required String redeId}) async =>
      sessao;

  @override
  Future<Painel> painel(SessaoMaster s) async => painelResposta;

  @override
  Future<String> senhaDe(SessaoMaster s, String rustdeskId) async {
    senhasPedidas.add(rustdeskId);
    return 'senha-de-$rustdeskId';
  }
}

class Cenario {
  final api = FakeApi();
  String marca = '';
  bool servico = true;
  final aplicadas = <String>[];
  String? erroAplicar;
  var n = 0;

  late final OmniaRede rede = OmniaRede(
    api: api,
    lerToken: () async => 't' * 43,
    gravarToken: (_) async {},
    meuRustdeskId: () => '555',
    nomeOriginal: 'PC',
    tipo: 'windows',
    lerRefreshMaster: () async => '',
    gravarRefreshMaster: (_) async {},
    intervalo: const Duration(hours: 1),
    aplicarAcessoMaster: (s) async {
      if (erroAplicar != null) return erroAplicar;
      aplicadas.add(s);
      return null;
    },
    servicoAtivo: () async => servico,
    lerMarcaAcesso: () async => marca,
    gravarMarcaAcesso: (m) async => marca = m,
    gerarSenha: () => 'Senha${++n}',
  );
}

void main() {
  group('regras', () {
    test(
        'gerarSenhaAcesso: 24 letras e números, com maiúscula, minúscula e número',
        () {
      final vistas = <String>{};
      for (var i = 0; i < 50; i++) {
        final s = gerarSenhaAcesso();
        expect(s.length, 24);
        expect(RegExp(r'^[A-Za-z0-9]+$').hasMatch(s), isTrue);
        expect(RegExp(r'[A-Z]').hasMatch(s), isTrue);
        expect(RegExp(r'[a-z]').hasMatch(s), isTrue);
        expect(RegExp(r'\d').hasMatch(s), isTrue);
        vistas.add(s);
      }
      expect(vistas.length, 50);
    });

    test('compartilhamentoDeDisco: tipo 0 ou sem tipo é pasta; impressora não',
        () {
      expect(compartilhamentoDeDisco('Path=C:\\Documentos\nType=0'), isTrue);
      expect(compartilhamentoDeDisco(''), isTrue);
      expect(compartilhamentoDeDisco('Path=HP\nType=1'), isFalse);
      expect(compartilhamentoDeDisco('Type=2147483648'), isFalse);
    });

    test('mensagens do acesso master', () {
      expect(mensagemErro('fora_da_rede'), contains('rede'));
      expect(mensagemErro('sem_acesso_master'), contains('OMNIA'));
    });
  });

  group('aplicar o acesso master no computador', () {
    test('grava a senha antes das opções e libera tudo, com aviso na tela',
        () async {
      final passos = <String>[];
      final erro = await applyMasterAccess(
        password: 'Abc12345xyz',
        setPermanentPassword: (p) async {
          passos.add('senha:$p');
          return true;
        },
        setOption: (k, v) async => passos.add('$k=$v'),
      );
      expect(erro, isNull);
      expect(passos.first, 'senha:Abc12345xyz');
      expect(
          passos,
          containsAll([
            'approve-mode=password',
            'verification-method=use-permanent-password',
            'access-mode=full',
            'allow-remote-config-modification=Y',
            'allow-hide-cm=',
          ]));
    });

    test('se a senha não grava, não mexe nas opções', () async {
      final passos = <String>[];
      final erro = await applyMasterAccess(
        password: 'x',
        setPermanentPassword: (_) async => false,
        setOption: (k, v) async => passos.add(k),
      );
      expect(erro, isNotNull);
      expect(passos, isEmpty);
    });
  });

  group('modelos e chamadas', () {
    test('DispositivoRede lê acesso_master e servico_ativo', () {
      final d = DispositivoRede.fromJson({
        'id': 'd',
        'rustdesk_id': '1',
        'acesso_master': true,
        'servico_ativo': false
      });
      expect(d.acessoMaster, isTrue);
      expect(d.servicoAtivo, isFalse);
    });

    test('PastasDaRede lê o nome do Windows do servidor', () {
      final p = PastasDaRede.fromJson({
        'servidor': {
          'rustdesk_id': '9',
          'nome': 'Servidor',
          'host': 'SVC-SERVIDOR',
          'pastas': ['Documentos']
        }
      })!;
      expect(p.host, 'SVC-SERVIDOR');
    });

    test('informarAcesso e senhaDe chamam as funções certas', () async {
      final pedidos = <http.Request>[];
      final api = OmniaRedeApi(
        url: 'https://t',
        anonKey: 'anon',
        client: MockClient((req) async {
          pedidos.add(req);
          final nome = req.url.pathSegments.last;
          return http.Response(
              jsonEncode(nome == 'omnia_senha_de' ? 'Xy9secreta' : 'ok'), 200,
              headers: {'content-type': 'application/json'});
        }),
      );
      await api.informarAcesso(
          token: 'tok', rustdeskId: '1', senha: 'S1', servico: true);
      expect(pedidos.last.url.path, '/rest/v1/rpc/omnia_informar_acesso');
      expect(jsonDecode(pedidos.last.body), {
        'p_token': 'tok',
        'p_rustdesk_id': '1',
        'p_senha': 'S1',
        'p_servico': true
      });
      final s = await api.senhaDe(sessao, '1');
      expect(s, 'Xy9secreta');
      expect(pedidos.last.url.path, '/rest/v1/rpc/omnia_senha_de');
      expect(pedidos.last.headers['Authorization'], 'Bearer acesso');
      expect(jsonDecode(pedidos.last.body), {'p_rustdesk_id': '1'});
    });
  });

  group('controlador', () {
    test('ao entrar na rede: aplica uma senha, publica a mesma e marca',
        () async {
      final c = Cenario();
      await c.rede.iniciar();
      expect(c.aplicadas, ['Senha1']);
      expect(c.api.informados.single, (senha: 'Senha1', servico: true));
      expect(c.marca, 'r1|s');
      expect(c.rede.acessoMasterAtivo, isTrue);
      c.rede.parar();
    });

    test(
        'se a publicação falha, publica a mesma senha depois sem aplicar outra',
        () async {
      final c = Cenario();
      c.api.erroInformar = OmniaRedeErro('sem_contato');
      await c.rede.iniciar();
      expect(c.marca, '');
      await c.rede.atualizar();
      expect(c.aplicadas, ['Senha1']);
      expect(c.api.informados.single.senha, 'Senha1');
      expect(c.marca, 'r1|s');
      c.rede.parar();
    });

    test('se aplicar falha, não publica nem marca', () async {
      final c = Cenario()..erroAplicar = 'não gravou';
      await c.rede.iniciar();
      expect(c.api.informados, isEmpty);
      expect(c.marca, '');
      expect(c.rede.acessoMasterAtivo, isFalse);
      c.rede.parar();
    });

    test('já marcado: não troca a senha; só avisa o serviço quando muda',
        () async {
      final c = Cenario()..marca = 'r1|s';
      await c.rede.iniciar();
      await c.rede.atualizar();
      expect(c.aplicadas, isEmpty);
      expect(c.api.informados, [(senha: null, servico: true)]);
      c.servico = false;
      await c.rede.atualizar();
      expect(c.api.informados.last, (senha: null, servico: false));
      expect(c.api.informados.length, 2);
      c.rede.parar();
    });

    test(
        'aplicada com o serviço parado: quando o serviço liga, troca a senha '
        'e publica de novo (o caso do servidor)', () async {
      final c = Cenario()..servico = false;
      await c.rede.iniciar();
      expect(c.aplicadas, ['Senha1']);
      expect(c.marca, 'r1|n');
      c.servico = true;
      await c.rede.atualizar();
      expect(c.aplicadas, ['Senha1', 'Senha2']);
      expect(c.api.informados.last, (senha: 'Senha2', servico: true));
      expect(c.marca, 'r1|s');
      await c.rede.atualizar();
      expect(c.aplicadas.length, 2, reason: 'não troca de novo');
      c.rede.parar();
    });

    test(
        'marca antiga (sem a situação do serviço) com serviço ativo troca uma vez',
        () async {
      final c = Cenario()..marca = 'r1';
      await c.rede.iniciar();
      expect(c.aplicadas, ['Senha1']);
      expect(c.marca, 'r1|s');
      c.rede.parar();
    });

    test('marca antiga com o serviço parado espera o serviço ligar', () async {
      final c = Cenario()
        ..marca = 'r1'
        ..servico = false;
      await c.rede.iniciar();
      expect(c.aplicadas, isEmpty);
      expect(c.api.informados.single, (senha: null, servico: false));
      c.servico = true;
      await c.rede.atualizar();
      expect(c.aplicadas, ['Senha1']);
      expect(c.marca, 'r1|s');
      c.rede.parar();
    });

    test('serviço desliga e liga de novo na mesma execução: troca a senha',
        () async {
      final c = Cenario()..marca = 'r1|s';
      await c.rede.iniciar();
      c.servico = false;
      await c.rede.atualizar();
      c.servico = true;
      await c.rede.atualizar();
      expect(c.aplicadas, ['Senha1']);
      expect(c.api.informados.last, (senha: 'Senha1', servico: true));
      c.rede.parar();
    });

    test('serviço religou e a gravação falhou: tenta de novo na volta seguinte',
        () async {
      final c = Cenario()..marca = 'r1|s';
      await c.rede.iniciar();
      c.servico = false;
      await c.rede.atualizar();
      c
        ..servico = true
        ..erroAplicar = 'serviço ainda subindo';
      await c.rede.atualizar();
      expect(c.aplicadas, isEmpty);
      c.erroAplicar = null;
      await c.rede.atualizar();
      expect(c.aplicadas, ['Senha2']);
      expect(c.marca, 'r1|s');
      c.rede.parar();
    });

    test('fora da rede apaga a marca', () async {
      final c = Cenario()..marca = 'r1|s';
      c.api.estado = const EstadoAparelho(registrado: true);
      await c.rede.iniciar();
      expect(c.marca, '');
      expect(c.aplicadas, isEmpty);
      expect(c.rede.acessoMasterAtivo, isFalse);
      c.rede.parar();
    });

    test(
        'master logado pega a senha só de computador da rede com acesso pronto',
        () async {
      final c = Cenario()..marca = 'r1|s';
      c.api.estado = const EstadoAparelho(
          registrado: true,
          redeId: 'r1',
          redeNome: 'GS',
          usuario: 'breno',
          nivel: 'master');
      c.api.painelResposta = Painel(
          redeId: 'r1',
          redeNome: 'GS',
          euId: 'm1',
          membros: const [],
          dispositivos: [pc('111'), pc('222', acesso: false)],
          convites: const []);
      await c.rede.iniciar();
      expect(await c.rede.senhaParaConectar('111'), isNull,
          reason: 'sem login de master');
      await c.rede.entrarMaster('breno', 'x', lembrar: false);
      expect(await c.rede.senhaParaConectar('1 1 1'), 'senha-de-111');
      expect(await c.rede.senhaParaConectar('222'), isNull);
      expect(await c.rede.senhaParaConectar('999'), isNull);
      expect(c.api.senhasPedidas, ['111']);
      c.rede.parar();
    });
  });
}
