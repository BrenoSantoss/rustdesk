import 'dart:convert';

import 'package:flutter_hbb/omnia/rede/api.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const servidorJson = {
  'servidor': {
    'rustdesk_id': '528128463',
    'nome': 'SVC-SERVIDOR',
    'ip_lan': '192.168.15.10',
    'pastas': ['Documentos', 'Fotos RH'],
    'atualizado_em': '2026-12-01T22:00:00+00:00',
  }
};

class FakeApi extends OmniaRedeApi {
  FakeApi() : super(url: 'https://x', anonKey: 'y');

  EstadoAparelho estado = const EstadoAparelho(registrado: true);
  PastasDaRede? pastas;
  final publicadas = <List<String>>[];
  String? ipPublicado;
  int leituras = 0;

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
  Future<void> publicarPastas(
      {required String token,
      required String rustdeskId,
      required String ipLan,
      required List<String> pastas}) async {
    ipPublicado = ipLan;
    publicadas.add(pastas);
  }

  @override
  Future<PastasDaRede?> pastasDaRede(
      {required String token, required String rustdeskId}) async {
    leituras++;
    return pastas;
  }
}

OmniaRede controlador(FakeApi api,
        {MinhasPastas? minhas, void Function(String, String)? conhecer}) =>
    OmniaRede(
      api: api,
      lerToken: () async => 't' * 43,
      gravarToken: (_) async {},
      meuRustdeskId: () => '555',
      nomeOriginal: 'PC',
      tipo: 'windows',
      lerRefreshMaster: () async => '',
      gravarRefreshMaster: (_) async {},
      intervalo: const Duration(hours: 1),
      lerMinhasPastas: minhas == null ? null : () async => minhas,
      aoConhecerServidor: conhecer,
    );

void main() {
  group('regras das pastas', () {
    test('lerCompartilhamentos tira vazias, administrativas e repetidas', () {
      expect(lerCompartilhamentos('Documentos\r\nFotos RH\r\n\r\nC\$\r\nDocumentos\r\n  Users  \r\n'),
          ['Documentos', 'Fotos RH', 'Users']);
      expect(lerCompartilhamentos(''), isEmpty);
    });

    test('ipLanPreferido prefere 192.168, depois 10, depois 172.16-31', () {
      expect(ipLanPreferido(['169.254.1.2', '10.0.0.5', '192.168.15.10']), '192.168.15.10');
      expect(ipLanPreferido(['8.8.8.8', '10.0.0.5']), '10.0.0.5');
      expect(ipLanPreferido(['172.20.1.1', '172.40.1.1']), '172.20.1.1');
      expect(ipLanPreferido(['8.8.8.8', '127.0.0.1']), '');
    });

    test('caminhoPasta', () {
      expect(caminhoPasta('192.168.15.10', 'Fotos RH'), r'\\192.168.15.10\Fotos RH');
    });

    test('mensagens novas', () {
      expect(mensagemErro('nao_compartilha'), isNot(contains('Tente de novo.')));
      expect(mensagemErro('pastas_invalidas'), isNot(contains('Tente de novo.')));
    });
  });

  group('PastasDaRede', () {
    test('lê o servidor das pastas', () {
      final p = PastasDaRede.fromJson(servidorJson)!;
      expect(p.servidorId, '528128463');
      expect(p.servidorNome, 'SVC-SERVIDOR');
      expect(p.ipLan, '192.168.15.10');
      expect(p.pastas, ['Documentos', 'Fotos RH']);
      expect(p.atualizadoEm, isNotNull);
    });

    test('sem servidor = null', () {
      expect(PastasDaRede.fromJson({'servidor': null}), isNull);
    });
  });

  group('API das pastas', () {
    late List<http.Request> pedidos;
    late OmniaRedeApi api;
    setUp(() {
      pedidos = [];
      api = OmniaRedeApi(
        url: 'https://t.supabase.co',
        anonKey: 'k',
        client: MockClient((req) async {
          pedidos.add(req);
          final nome = req.url.pathSegments.last;
          final corpo = nome == 'omnia_pastas_da_rede' ? jsonEncode(servidorJson) : jsonEncode('ok');
          return http.Response(corpo, 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }),
      );
    });

    test('publicarPastas manda IP e lista', () async {
      await api.publicarPastas(token: 't', rustdeskId: '1', ipLan: '192.168.15.10', pastas: ['A', 'B']);
      expect(pedidos.single.url.path, '/rest/v1/rpc/omnia_publicar_pastas');
      expect(jsonDecode(pedidos.single.body),
          {'p_token': 't', 'p_rustdesk_id': '1', 'p_ip_lan': '192.168.15.10', 'p_pastas': ['A', 'B']});
    });

    test('pastasDaRede devolve o servidor', () async {
      final p = await api.pastasDaRede(token: 't', rustdeskId: '1');
      expect(p!.pastas, hasLength(2));
    });

    test('definirUsuario e definirCompartilha', () async {
      const s = SessaoMaster(accessToken: 'a', refreshToken: 'r', expiraEm: null);
      await api.definirUsuario(s, 'd1', 'm2');
      expect(jsonDecode(pedidos.last.body), {'p_dispositivo_id': 'd1', 'p_membro_id': 'm2'});
      expect(pedidos.last.headers['Authorization'], 'Bearer a');
      await api.definirCompartilha(s, 'd1', true);
      expect(pedidos.last.url.path, '/rest/v1/rpc/omnia_definir_compartilha');
      expect(jsonDecode(pedidos.last.body), {'p_dispositivo_id': 'd1', 'p_compartilha': true});
    });
  });

  group('controlador e pastas', () {
    test('o servidor publica o IP e as próprias pastas', () async {
      final api = FakeApi()
        ..estado = const EstadoAparelho(
            registrado: true, redeId: 'r1', redeNome: 'GS', compartilhaPastas: true);
      final c = controlador(api,
          minhas: const MinhasPastas(ip: '192.168.15.10', pastas: ['Documentos']));
      await c.iniciar();
      expect(api.publicadas.single, ['Documentos']);
      expect(api.ipPublicado, '192.168.15.10');
      expect(c.minhasPastas, ['Documentos']);
      // Dentro do intervalo de 5 min não publica de novo.
      await c.atualizar();
      expect(api.publicadas, hasLength(1));
      c.parar();
    });

    test('computador da rede lê o servidor e se configura sozinho', () async {
      final api = FakeApi()
        ..estado = const EstadoAparelho(registrado: true, redeId: 'r1', redeNome: 'GS')
        ..pastas = PastasDaRede.fromJson(servidorJson);
      String? id;
      String? ip;
      final c = controlador(api, conhecer: (a, b) {
        id = a;
        ip = b;
      });
      await c.iniciar();
      expect(c.pastasDaRede!.pastas, ['Documentos', 'Fotos RH']);
      expect(id, '528128463');
      expect(ip, '192.168.15.10');
      expect(api.publicadas, isEmpty);
      c.parar();
    });

    test('carregarPastas lê na hora', () async {
      final api = FakeApi()
        ..estado = const EstadoAparelho(registrado: true, redeId: 'r1', redeNome: 'GS')
        ..pastas = PastasDaRede.fromJson(servidorJson);
      final c = controlador(api);
      await c.iniciar();
      final antes = api.leituras;
      expect(await c.carregarPastas(), isNull);
      expect(api.leituras, antes + 1);
      c.parar();
    });
  });
}
