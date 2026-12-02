// OMNIA: cliente HTTP do cadastro da rede (Supabase).
//
// Três portas:
//   - funções SQL: POST {url}/rest/v1/rpc/<nome>, parâmetros com "p_";
//   - login do master: POST {url}/auth/v1/token?grant_type=...;
//   - função omnia-admin: POST {url}/functions/v1/omnia-admin {"acao": ...}.
// Sem dependência do app, para testar com `flutter test` e um MockClient.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:http/http.dart' as http;

class OmniaRedeErro implements Exception {
  OmniaRedeErro(this.codigo, {this.status});

  /// Código do cadastro (ex.: convite_pendente) ou sem_contato.
  final String codigo;
  final int? status;

  String get mensagem => mensagemErro(codigo);

  @override
  String toString() =>
      'OmniaRedeErro($codigo${status == null ? '' : ', $status'})';
}

class SessaoMaster {
  const SessaoMaster({
    required this.accessToken,
    required this.refreshToken,
    required this.expiraEm,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime? expiraEm;

  factory SessaoMaster.fromJson(Map<String, dynamic> j) {
    final segundos = j['expires_in'];
    return SessaoMaster(
      accessToken: j['access_token'] as String? ?? '',
      refreshToken: j['refresh_token'] as String? ?? '',
      expiraEm: segundos is num
          ? DateTime.now().add(Duration(seconds: segundos.toInt()))
          : null,
    );
  }
}

class OmniaRedeApi {
  OmniaRedeApi({
    required this.url,
    required this.anonKey,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final String url;
  final String anonKey;
  final Duration timeout;
  final http.Client _client;

  /// A chave pública vai só no "apikey": a chave nova do Supabase
  /// (sb_publishable_...) não é JWT e é recusada como Bearer. O Bearer só
  /// leva o access token do master.
  Map<String, String> _cabecalhos(String bearer) => {
        'apikey': anonKey,
        if (bearer != anonKey) 'Authorization': 'Bearer $bearer',
        'Content-Type': 'application/json',
      };

  Future<dynamic> _post(Uri uri, Map<String, dynamic> corpo, String bearer) async {
    final http.Response r;
    try {
      r = await _client
          .post(uri, headers: _cabecalhos(bearer), body: jsonEncode(corpo))
          .timeout(timeout);
    } catch (_) {
      // Sem internet, tempo esgotado, DNS, certificado: tudo é "sem contato".
      throw OmniaRedeErro('sem_contato');
    }
    final texto = utf8.decode(r.bodyBytes, allowMalformed: true);
    dynamic dados;
    try {
      dados = texto.isEmpty ? null : jsonDecode(texto);
    } catch (_) {
      dados = null;
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return dados;
    throw _erro(r.statusCode, dados);
  }

  OmniaRedeErro _erro(int status, dynamic dados) {
    if (status == 401) return OmniaRedeErro('sessao_expirada', status: 401);
    if (dados is Map) {
      final erro = dados['erro'];
      if (erro is String && erro.isNotEmpty) {
        return OmniaRedeErro(erro, status: status);
      }
      if (dados['error'] == 'invalid_grant' ||
          dados['error_code'] == 'invalid_credentials') {
        return OmniaRedeErro('usuario_ou_senha', status: status);
      }
      final msg = dados['message'];
      if (msg is String && msg.isNotEmpty) {
        return OmniaRedeErro(msg, status: status);
      }
    }
    return OmniaRedeErro('erro_interno', status: status);
  }

  Future<dynamic> _rpc(String nome, Map<String, dynamic> args,
          {String? bearer}) =>
      _post(Uri.parse('$url/rest/v1/rpc/$nome'), args, bearer ?? anonKey);

  Future<dynamic> _funcao(Map<String, dynamic> corpo, String bearer) =>
      _post(Uri.parse('$url/functions/v1/omnia-admin'), corpo, bearer);

  Map<String, dynamic> _mapa(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  // Aparelho (o token é a credencial) -------------------------------------

  Future<String> registrar({
    required String token,
    required String rustdeskId,
    required String nome,
    required String tipo,
  }) async {
    final r = await _rpc('omnia_registrar_aparelho', {
      'p_token': token,
      'p_rustdesk_id': rustdeskId,
      'p_nome': nome,
      'p_tipo': tipo,
    });
    return r is String ? r : 'ok';
  }

  Future<EstadoAparelho> meuEstado(
      {required String token, required String rustdeskId}) async {
    final r = await _rpc(
        'omnia_meu_estado', {'p_token': token, 'p_rustdesk_id': rustdeskId});
    return EstadoAparelho.fromJson(_mapa(r));
  }

  Future<EstadoAparelho> responderConvite({
    required String token,
    required String rustdeskId,
    required String conviteId,
    required bool aceitar,
  }) async {
    final r = await _rpc('omnia_responder_convite', {
      'p_token': token,
      'p_rustdesk_id': rustdeskId,
      'p_convite_id': conviteId,
      'p_aceitar': aceitar,
    });
    return EstadoAparelho.fromJson(_mapa(r));
  }

  /// O servidor das pastas publica o IP da rede local e as pastas.
  Future<void> publicarPastas({
    required String token,
    required String rustdeskId,
    required String ipLan,
    required List<String> pastas,
  }) async {
    await _rpc('omnia_publicar_pastas', {
      'p_token': token,
      'p_rustdesk_id': rustdeskId,
      'p_ip_lan': ipLan,
      'p_pastas': pastas,
    });
  }

  /// O servidor das pastas da rede, ou null se ninguém compartilha.
  Future<PastasDaRede?> pastasDaRede(
      {required String token, required String rustdeskId}) async {
    final r = await _rpc('omnia_pastas_da_rede',
        {'p_token': token, 'p_rustdesk_id': rustdeskId});
    return PastasDaRede.fromJson(_mapa(r));
  }

  /// O computador guarda a senha do acesso master (null = mantém a que está)
  /// e diz se o serviço do OMNIA está ativo nele.
  Future<void> informarAcesso({
    required String token,
    required String rustdeskId,
    String? senha,
    required bool servico,
  }) async {
    await _rpc('omnia_informar_acesso', {
      'p_token': token,
      'p_rustdesk_id': rustdeskId,
      'p_senha': senha,
      'p_servico': servico,
    });
  }

  // Login do master ---------------------------------------------------------

  Future<SessaoMaster> entrar({
    required String usuario,
    required String senha,
    required String redeId,
  }) async {
    final r = await _post(
      Uri.parse('$url/auth/v1/token?grant_type=password'),
      {'email': emailSintetico(usuario, redeId), 'password': senha},
      anonKey,
    );
    return SessaoMaster.fromJson(_mapa(r));
  }

  Future<SessaoMaster> renovar(String refreshToken) async {
    try {
      final r = await _post(
        Uri.parse('$url/auth/v1/token?grant_type=refresh_token'),
        {'refresh_token': refreshToken},
        anonKey,
      );
      return SessaoMaster.fromJson(_mapa(r));
    } on OmniaRedeErro catch (e) {
      if (e.codigo == 'sem_contato') rethrow;
      throw OmniaRedeErro('sessao_expirada', status: e.status);
    }
  }

  // Master (sessão do Supabase Auth) ---------------------------------------

  Future<Painel> painel(SessaoMaster s) async =>
      Painel.fromJson(_mapa(await _rpc('omnia_painel', {}, bearer: s.accessToken)));

  Future<void> convidar(
    SessaoMaster s, {
    required String rustdeskId,
    String? membroId,
    required bool compartilhaPastas,
  }) async {
    await _rpc(
        'omnia_convidar',
        {
          'p_rustdesk_id': rustdeskId,
          'p_membro_id': membroId,
          'p_compartilha': compartilhaPastas,
        },
        bearer: s.accessToken);
  }

  Future<void> cancelarConvite(SessaoMaster s, String id) async {
    await _rpc('omnia_cancelar_convite', {'p_id': id}, bearer: s.accessToken);
  }

  Future<void> renomear(SessaoMaster s, String dispositivoId, String apelido) async {
    await _rpc('omnia_renomear',
        {'p_dispositivo_id': dispositivoId, 'p_apelido': apelido},
        bearer: s.accessToken);
  }

  Future<void> editarMembro(SessaoMaster s, String membroId,
      {required String nome, required String nivel}) async {
    await _rpc('omnia_editar_membro',
        {'p_membro_id': membroId, 'p_nome': nome, 'p_nivel': nivel},
        bearer: s.accessToken);
  }

  /// Troca quem usa o computador; membroId null = sem pessoa.
  Future<void> definirUsuario(
      SessaoMaster s, String dispositivoId, String? membroId) async {
    await _rpc('omnia_definir_usuario',
        {'p_dispositivo_id': dispositivoId, 'p_membro_id': membroId},
        bearer: s.accessToken);
  }

  Future<void> definirCompartilha(
      SessaoMaster s, String dispositivoId, bool compartilha) async {
    await _rpc('omnia_definir_compartilha',
        {'p_dispositivo_id': dispositivoId, 'p_compartilha': compartilha},
        bearer: s.accessToken);
  }

  Future<void> liberarId(SessaoMaster s, String rustdeskId) async {
    await _rpc('omnia_liberar_id', {'p_rustdesk_id': rustdeskId},
        bearer: s.accessToken);
  }

  /// Senha do acesso master de um computador da rede (só o master lê).
  Future<String> senhaDe(SessaoMaster s, String rustdeskId) async {
    final r = await _rpc('omnia_senha_de', {'p_rustdesk_id': rustdeskId},
        bearer: s.accessToken);
    if (r is String && r.isNotEmpty) return r;
    throw OmniaRedeErro('sem_acesso_master');
  }

  Future<void> removerAparelho(SessaoMaster s, String dispositivoId) async {
    await _rpc('omnia_remover_aparelho', {'p_dispositivo_id': dispositivoId},
        bearer: s.accessToken);
  }

  // Função omnia-admin ------------------------------------------------------

  Future<String> criarRede({
    required String token,
    required String rustdeskId,
    required String nomeRede,
    required String usuario,
    required String nome,
    required String senha,
  }) async {
    final r = await _funcao({
      'acao': 'criar_rede',
      'token': token,
      'rustdesk_id': rustdeskId,
      'nome_rede': nomeRede,
      'usuario': usuario,
      'nome': nome,
      'senha': senha,
    }, anonKey);
    return _mapa(r)['rede_id'] as String? ?? '';
  }

  Future<void> criarUsuario(
    SessaoMaster s, {
    required String usuario,
    required String nome,
    required String nivel,
    required String senha,
  }) async {
    await _funcao({
      'acao': 'criar_usuario',
      'usuario': usuario,
      'nome': nome,
      'nivel': nivel,
      'senha': senha,
    }, s.accessToken);
  }

  Future<void> trocarSenha(SessaoMaster s, String membroId, String senha) async {
    await _funcao(
        {'acao': 'trocar_senha', 'membro_id': membroId, 'senha': senha},
        s.accessToken);
  }

  Future<void> desativarMembro(SessaoMaster s, String membroId) async {
    await _funcao(
        {'acao': 'desativar_membro', 'membro_id': membroId}, s.accessToken);
  }
}
