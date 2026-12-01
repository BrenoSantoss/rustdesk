import 'package:flutter_hbb/omnia/rede/api.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_test/flutter_test.dart';

const semRede = EstadoAparelho(registrado: true);
EstadoAparelho naRede({String nivel = 'master', List<Convite> convites = const []}) =>
    EstadoAparelho(
        registrado: true,
        redeId: 'r1',
        redeNome: 'GS',
        usuario: 'breno',
        nivel: nivel,
        convites: convites);
const convite = Convite(
    id: 'c1',
    redeNome: 'GS',
    convidadoPor: 'Breno',
    usuario: 'joao',
    compartilhaPastas: false,
    expiraEm: null);
const sessao = SessaoMaster(accessToken: 'a', refreshToken: 'r', expiraEm: null);
const painelVazio = Painel(
    redeId: 'r1', redeNome: 'GS', euId: 'm1', membros: [], dispositivos: [], convites: []);

class FakeApi extends OmniaRedeApi {
  FakeApi() : super(url: 'https://x', anonKey: 'y');

  String registro = 'ok';
  final estados = <Object>[]; // EstadoAparelho ou OmniaRedeErro, um por chamada
  EstadoAparelho ultimo = semRede;
  final painelRespostas = <Object>[];
  Object renovarResposta = sessao;
  int registrarChamadas = 0;
  int renovarChamadas = 0;
  String? tokenRegistrado;

  @override
  Future<String> registrar(
      {required String token, required String rustdeskId, required String nome, required String tipo}) async {
    registrarChamadas++;
    tokenRegistrado = token;
    return registro;
  }

  @override
  Future<EstadoAparelho> meuEstado({required String token, required String rustdeskId}) async {
    final r = estados.isNotEmpty ? estados.removeAt(0) : ultimo;
    if (r is OmniaRedeErro) throw r;
    ultimo = r as EstadoAparelho;
    return ultimo;
  }

  @override
  Future<EstadoAparelho> responderConvite(
      {required String token, required String rustdeskId, required String conviteId, required bool aceitar}) async {
    ultimo = aceitar ? naRede(nivel: 'usuario') : semRede;
    return ultimo;
  }

  @override
  Future<SessaoMaster> entrar({required String usuario, required String senha, required String redeId}) async =>
      sessao;

  @override
  Future<SessaoMaster> renovar(String refreshToken) async {
    renovarChamadas++;
    final r = renovarResposta;
    if (r is OmniaRedeErro) throw r;
    return r as SessaoMaster;
  }

  @override
  Future<Painel> painel(SessaoMaster s) async {
    final r = painelRespostas.isNotEmpty ? painelRespostas.removeAt(0) : painelVazio;
    if (r is OmniaRedeErro) throw r;
    return r as Painel;
  }
}

class Cenario {
  Cenario({this.comApi = true, String tokenSalvo = '', String refreshSalvo = ''})
      : _token = tokenSalvo,
        _refresh = refreshSalvo;

  final bool comApi;
  final api = FakeApi();
  String _token;
  String _refresh;
  final refreshGravados = <String?>[];
  final tokensGravados = <String>[];

  late final OmniaRede rede = OmniaRede(
    api: comApi ? api : null,
    lerToken: () async => _token,
    gravarToken: (t) async {
      tokensGravados.add(t);
      _token = t;
    },
    meuRustdeskId: () => '555',
    nomeOriginal: 'PC-TESTE',
    tipo: 'windows',
    lerRefreshMaster: () async => _refresh,
    gravarRefreshMaster: (r) async {
      refreshGravados.add(r);
      _refresh = r ?? '';
    },
    intervalo: const Duration(milliseconds: 20),
  );
}

void main() {
  test('iniciar sem token gera, grava e registra', () async {
    final c = Cenario();
    await c.rede.iniciar();
    expect(c.tokensGravados.single.length, 43);
    expect(c.api.tokenRegistrado, c.tokensGravados.single);
    expect(c.rede.fase, FaseRede.semRede);
    c.rede.parar();
  });

  test('token já salvo não é trocado', () async {
    final c = Cenario(tokenSalvo: 'x' * 43);
    await c.rede.iniciar();
    expect(c.tokensGravados, isEmpty);
    expect(c.api.tokenRegistrado, 'x' * 43);
    c.rede.parar();
  });

  test('já registrado com outra chave', () async {
    final c = Cenario()..api.registro = 'ja_registrado';
    await c.rede.iniciar();
    expect(c.rede.fase, FaseRede.jaRegistrado);
    c.rede.parar();
  });

  test('OmniaRede: falha de rede vira semContato e se recupera', () async {
    final c = Cenario();
    c.api.estados.addAll([OmniaRedeErro('sem_contato'), naRede()]);
    await c.rede.iniciar();
    expect(c.rede.fase, FaseRede.semContato);
    await Future.delayed(const Duration(milliseconds: 80));
    expect(c.rede.fase, FaseRede.naRede);
    c.rede.parar();
  });

  test('responder aceitar atualiza para naRede e limpa o convite', () async {
    final c = Cenario();
    c.api.ultimo = const EstadoAparelho(registrado: true, convites: [convite]);
    await c.rede.iniciar();
    expect(c.rede.estado!.convites, hasLength(1));
    final msg = await c.rede.responder(convite, true);
    expect(msg, isNull);
    expect(c.rede.fase, FaseRede.naRede);
    expect(c.rede.estado!.convites, isEmpty);
    c.rede.parar();
  });

  test('OmniaRede: 401 renova a sessão e repete uma vez', () async {
    final c = Cenario();
    c.api.ultimo = naRede();
    await c.rede.iniciar();
    expect(await c.rede.entrarMaster('breno', 'Omnia2026', lembrar: false), isNull);
    c.api.painelRespostas.addAll([OmniaRedeErro('sessao_expirada', status: 401), painelVazio]);
    await c.rede.atualizarPainel();
    expect(c.api.renovarChamadas, 1);
    expect(c.rede.painel, isNotNull);
    expect(c.rede.master, isNotNull);
    c.rede.parar();
  });

  test('renovação falhou derruba o master com aviso', () async {
    final c = Cenario();
    c.api.ultimo = naRede();
    await c.rede.iniciar();
    await c.rede.entrarMaster('breno', 'Omnia2026', lembrar: true);
    c.api.painelRespostas.add(OmniaRedeErro('sessao_expirada', status: 401));
    c.api.renovarResposta = OmniaRedeErro('sessao_expirada');
    await c.rede.atualizarPainel();
    expect(c.rede.master, isNull);
    expect(c.rede.painel, isNull);
    expect(c.rede.aviso, 'Entre de novo como master.');
    expect(c.refreshGravados.last, isNull);
    c.rede.parar();
  });

  test('entrarMaster com lembrar grava o refresh; sem lembrar grava null', () async {
    final c = Cenario();
    c.api.ultimo = naRede();
    await c.rede.iniciar();
    await c.rede.entrarMaster('breno', 'Omnia2026', lembrar: true);
    expect(c.refreshGravados.last, 'r');
    await c.rede.entrarMaster('breno', 'Omnia2026', lembrar: false);
    expect(c.refreshGravados.last, isNull);
    c.rede.parar();
  });

  test('refresh salvo entra como master ao iniciar', () async {
    final c = Cenario(refreshSalvo: 'r-salvo');
    c.api.ultimo = naRede();
    await c.rede.iniciar();
    expect(c.api.renovarChamadas, 1);
    expect(c.rede.master, isNotNull);
    expect(c.rede.painel, isNotNull);
    c.rede.parar();
  });

  test('sem cadastro configurado fica naoConfigurado e não chama nada', () async {
    final c = Cenario(comApi: false);
    await c.rede.iniciar();
    expect(c.rede.fase, FaseRede.naoConfigurado);
    expect(c.api.registrarChamadas, 0);
    c.rede.parar();
  });

  test('situacao sem painel é podeConvidar', () {
    final c = Cenario();
    expect(c.rede.situacao('123'), SituacaoConvidar.podeConvidar);
  });
}
