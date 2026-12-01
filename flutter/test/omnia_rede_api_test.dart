import 'dart:convert';

import 'package:flutter_hbb/omnia/rede/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const url = 'https://teste.supabase.co';
const anon = 'chave-anon';

class Gravador {
  final pedidos = <http.Request>[];
  late http.Response Function(http.Request) responder;

  OmniaRedeApi api() => OmniaRedeApi(
        url: url,
        anonKey: anon,
        client: MockClient((req) async {
          pedidos.add(req);
          return responder(req);
        }),
      );

  Map<String, dynamic> get corpo =>
      jsonDecode(pedidos.last.body) as Map<String, dynamic>;
}

http.Response json(Object? corpo, [int status = 200]) => http.Response(
      jsonEncode(corpo),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

const sessao = SessaoMaster(
    accessToken: 'acesso', refreshToken: 'renova', expiraEm: null);

void main() {
  late Gravador g;
  setUp(() => g = Gravador());

  test('meuEstado: URL, cabeçalhos, corpo e resposta', () async {
    g.responder = (_) => json({'registrado': false});
    final e = await g.api().meuEstado(token: 't', rustdeskId: '1');
    final req = g.pedidos.single;
    expect(req.method, 'POST');
    expect(req.url.toString(), '$url/rest/v1/rpc/omnia_meu_estado');
    expect(req.headers['apikey'], anon);
    // A chave pública vai só no apikey: a nova (sb_publishable_...) não é
    // JWT e não pode ir como Bearer.
    expect(req.headers.containsKey('Authorization'), isFalse);
    expect(g.corpo, {'p_token': 't', 'p_rustdesk_id': '1'});
    expect(e.registrado, isFalse);
  });

  test('registrar devolve o texto da função', () async {
    g.responder = (_) => json('ja_registrado');
    final r = await g.api().registrar(
        token: 't', rustdeskId: '1', nome: 'PC', tipo: 'windows');
    expect(r, 'ja_registrado');
    expect(g.corpo, {
      'p_token': 't',
      'p_rustdesk_id': '1',
      'p_nome': 'PC',
      'p_tipo': 'windows',
    });
  });

  test('erro do banco vira o código', () async {
    g.responder = (_) =>
        json({'message': 'convite_pendente', 'code': 'P0001'}, 400);
    expect(
        () => g.api().convidar(sessao,
            rustdeskId: '9', membroId: null, compartilhaPastas: false),
        throwsA(isA<OmniaRedeErro>()
            .having((e) => e.codigo, 'codigo', 'convite_pendente')));
  });

  test('convidar manda a sessão do master e os parâmetros', () async {
    g.responder = (_) => json({'id': 'c1', 'destino_registrado': true});
    await g.api().convidar(sessao,
        rustdeskId: '9', membroId: 'm2', compartilhaPastas: true);
    expect(g.pedidos.single.url.path, '/rest/v1/rpc/omnia_convidar');
    expect(g.pedidos.single.headers['Authorization'], 'Bearer acesso');
    expect(g.corpo,
        {'p_rustdesk_id': '9', 'p_membro_id': 'm2', 'p_compartilha': true});
  });

  test('falha de rede vira sem_contato', () async {
    final api = OmniaRedeApi(
        url: url,
        anonKey: anon,
        client: MockClient((_) async => throw http.ClientException('caiu')));
    expect(() => api.meuEstado(token: 't', rustdeskId: '1'),
        throwsA(isA<OmniaRedeErro>().having((e) => e.codigo, 'codigo', 'sem_contato')));
  });

  test('entrar usa o e-mail sintético e devolve a sessão', () async {
    g.responder = (_) =>
        json({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600});
    final antes = DateTime.now();
    final s = await g.api().entrar(usuario: 'breno', senha: 'Omnia2026', redeId: 'r1');
    final req = g.pedidos.single;
    expect(req.url.path, '/auth/v1/token');
    expect(req.url.queryParameters['grant_type'], 'password');
    expect(g.corpo, {'email': 'breno@r1.omnia.invalid', 'password': 'Omnia2026'});
    expect(s.accessToken, 'a');
    expect(s.refreshToken, 'r');
    expect(s.expiraEm!.difference(antes).inMinutes, inInclusiveRange(59, 61));
  });

  test('senha errada vira usuario_ou_senha (formato antigo e novo)', () async {
    g.responder = (_) => json({'error': 'invalid_grant'}, 400);
    expect(() => g.api().entrar(usuario: 'b', senha: 'x', redeId: 'r'),
        throwsA(isA<OmniaRedeErro>().having((e) => e.codigo, 'codigo', 'usuario_ou_senha')));
    g.responder = (_) => json(
        {'code': 400, 'error_code': 'invalid_credentials', 'msg': 'Invalid login credentials'}, 400);
    expect(() => g.api().entrar(usuario: 'b', senha: 'x', redeId: 'r'),
        throwsA(isA<OmniaRedeErro>().having((e) => e.codigo, 'codigo', 'usuario_ou_senha')));
  });

  test('renovar com refresh inválido vira sessao_expirada', () async {
    g.responder = (_) => json({'error': 'invalid_grant'}, 400);
    expect(() => g.api().renovar('velho'),
        throwsA(isA<OmniaRedeErro>().having((e) => e.codigo, 'codigo', 'sessao_expirada')));
  });

  test('renovar manda o refresh token', () async {
    g.responder = (_) =>
        json({'access_token': 'a2', 'refresh_token': 'r2', 'expires_in': 3600});
    final s = await g.api().renovar('velho');
    expect(g.pedidos.single.url.queryParameters['grant_type'], 'refresh_token');
    expect(g.corpo, {'refresh_token': 'velho'});
    expect(s.accessToken, 'a2');
  });

  test('painel: 401 vira sessao_expirada', () async {
    g.responder = (_) => json({'code': 'PGRST301', 'message': 'JWT expired'}, 401);
    expect(() => g.api().painel(sessao),
        throwsA(isA<OmniaRedeErro>()
            .having((e) => e.codigo, 'codigo', 'sessao_expirada')
            .having((e) => e.status, 'status', 401)));
  });

  test('criarRede chama a função só com a chave pública', () async {
    g.responder = (_) => json({'rede_id': 'r1'});
    final id = await g.api().criarRede(
        token: 't', rustdeskId: '1', nomeRede: 'GS', usuario: 'breno', nome: 'Breno', senha: 'Omnia2026');
    expect(id, 'r1');
    expect(g.pedidos.single.url.toString(), '$url/functions/v1/omnia-admin');
    expect(g.pedidos.single.headers['apikey'], anon);
    expect(g.pedidos.single.headers.containsKey('Authorization'), isFalse);
    expect(g.corpo['acao'], 'criar_rede');
    expect(g.corpo['nome_rede'], 'GS');
  });

  test('erro da função vira o código', () async {
    g.responder = (_) => json({'erro': 'rede_ja_existe'}, 400);
    expect(
        () => g.api().criarRede(
            token: 't', rustdeskId: '1', nomeRede: 'GS', usuario: 'b', nome: 'B', senha: 'Omnia2026'),
        throwsA(isA<OmniaRedeErro>().having((e) => e.codigo, 'codigo', 'rede_ja_existe')));
  });

  test('a senha não aparece no texto do erro', () async {
    g.responder = (_) => json({'erro': 'senha_fraca'}, 400);
    try {
      await g.api().criarUsuario(sessao,
          usuario: 'ana', nome: 'Ana', nivel: 'usuario', senha: 'Omnia2026');
      fail('devia lançar');
    } on OmniaRedeErro catch (e) {
      expect(e.codigo, 'senha_fraca');
      expect(e.toString(), isNot(contains('Omnia2026')));
      expect(e.mensagem, contains('8 ou mais'));
    }
    expect(g.pedidos.single.headers['Authorization'], 'Bearer acesso');
    expect(g.corpo['acao'], 'criar_usuario');
  });

  test('editarMembro, trocarSenha e desativarMembro', () async {
    g.responder = (_) => http.Response('', 204);
    await g.api().editarMembro(sessao, 'm2', nome: 'João', nivel: 'tecnico');
    expect(g.corpo, {'p_membro_id': 'm2', 'p_nome': 'João', 'p_nivel': 'tecnico'});
    g.responder = (_) => json({});
    await g.api().trocarSenha(sessao, 'm2', 'Nova2026x');
    expect(g.corpo, {'acao': 'trocar_senha', 'membro_id': 'm2', 'senha': 'Nova2026x'});
    await g.api().desativarMembro(sessao, 'm2');
    expect(g.corpo, {'acao': 'desativar_membro', 'membro_id': 'm2'});
  });
}
