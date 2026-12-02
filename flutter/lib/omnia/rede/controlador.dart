// OMNIA: controlador da rede intranet.
//
// Guarda o estado deste computador no cadastro, confere a cada 30 s com o
// app aberto (convites, rede, usuário) e cuida da sessão do master.
// Sem dependência do app: quem liga ao `bind` é rede_app.dart.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_hbb/omnia/rede/api.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';

enum FaseRede {
  naoConfigurado,
  carregando,
  semContato,
  jaRegistrado,
  semRede,
  naRede
}

class OmniaRede extends ChangeNotifier {
  OmniaRede({
    this.api,
    required this.lerToken,
    required this.gravarToken,
    required this.meuRustdeskId,
    required this.nomeOriginal,
    required this.tipo,
    required this.lerRefreshMaster,
    required this.gravarRefreshMaster,
    this.intervalo = const Duration(seconds: 30),
    this.lerMinhasPastas,
    this.aoConhecerServidor,
    this.intervaloPastas = const Duration(minutes: 5),
    this.aplicarAcessoMaster,
    this.servicoAtivo,
    this.lerMarcaAcesso,
    this.gravarMarcaAcesso,
    this.gerarSenha = gerarSenhaAcesso,
  }) : fase = api == null ? FaseRede.naoConfigurado : FaseRede.carregando;

  /// Grava neste computador a senha do acesso master e as opções que liberam
  /// tudo. Devolve null ou a mensagem. Null aqui = este app não aplica (ex.:
  /// celular).
  final Future<String?> Function(String senha)? aplicarAcessoMaster;

  /// O OMNIA deste computador roda como serviço?
  final Future<bool> Function()? servicoAtivo;

  /// Marca local: o ID da rede para a qual o acesso master já foi aplicado.
  final Future<String> Function()? lerMarcaAcesso;
  final Future<void> Function(String)? gravarMarcaAcesso;
  final String Function() gerarSenha;

  /// Este computador já liberou o acesso master para a rede dele.
  bool acessoMasterAtivo = false;

  /// Senha já aplicada aqui mas ainda não guardada no cadastro.
  String? _senhaPendente;
  bool? _servicoInformado;

  /// Situação do serviço na volta anterior desta execução (null = primeira).
  bool? _servicoAnterior;

  /// No servidor das pastas: lê o IP da rede local e as pastas compartilhadas
  /// deste computador, para publicar no cadastro.
  final Future<MinhasPastas> Function()? lerMinhasPastas;

  /// Nos outros computadores: chamado com o ID e o IP do servidor das pastas,
  /// para configurar o cartão do servidor sem ninguém digitar.
  final void Function(String servidorId, String ipLan)? aoConhecerServidor;
  final Duration intervaloPastas;

  /// Pastas deste computador (quando ele é o servidor das pastas).
  List<String> minhasPastas = const [];

  /// O servidor das pastas da rede (nos outros computadores).
  PastasDaRede? pastasDaRede;
  DateTime? _ultimaPublicacao;
  DateTime? _ultimaLeitura;

  final OmniaRedeApi? api;
  final Future<String> Function() lerToken;
  final Future<void> Function(String) gravarToken;
  final String Function() meuRustdeskId;
  final String nomeOriginal;
  final String tipo;
  final Future<String> Function() lerRefreshMaster;
  final Future<void> Function(String?) gravarRefreshMaster;
  final Duration intervalo;

  FaseRede fase;
  EstadoAparelho? estado;
  SessaoMaster? master;
  Painel? painel;

  /// Recado para o master (sessão caiu, erro numa ação).
  String? aviso;
  bool ocupado = false;

  String? _token;
  Timer? _timer;
  bool _atualizando = false;
  bool _registrado = false;
  bool _lembrar = false;

  bool get masterLogado => master != null;

  Future<void> iniciar() async {
    if (api == null) {
      fase = FaseRede.naoConfigurado;
      notifyListeners();
      return;
    }
    if (_timer != null) return;
    var t = await lerToken();
    if (t.isEmpty) {
      t = gerarToken();
      await gravarToken(t);
    }
    _token = t;
    await atualizar();
    _timer = Timer.periodic(intervalo, (_) => atualizar());

    final refresh = await lerRefreshMaster();
    if (refresh.isNotEmpty && estado?.souMaster == true) {
      try {
        master = await api!.renovar(refresh);
        _lembrar = true;
        await gravarRefreshMaster(master!.refreshToken);
        await atualizarPainel();
      } on OmniaRedeErro catch (e) {
        if (e.codigo == 'sessao_expirada') await gravarRefreshMaster(null);
      }
      notifyListeners();
    }
  }

  Future<void> atualizar() async {
    final token = _token;
    final id = meuRustdeskId();
    if (api == null || token == null || id.isEmpty || _atualizando) return;
    _atualizando = true;
    try {
      if (!_registrado) {
        final r = await api!.registrar(
            token: token, rustdeskId: id, nome: nomeOriginal, tipo: tipo);
        if (r == 'ja_registrado') {
          fase = FaseRede.jaRegistrado;
          return;
        }
        _registrado = true;
      }
      final e = await api!.meuEstado(token: token, rustdeskId: id);
      if (!e.registrado) {
        // O master liberou o ID: registra de novo na próxima volta.
        _registrado = false;
      }
      estado = e;
      fase = e.naRede ? FaseRede.naRede : FaseRede.semRede;
      await _pastas(token, id, e);
      await _acessoMaster(token, id, e);
    } on OmniaRedeErro catch (e) {
      if (e.codigo == 'sem_contato') {
        fase = FaseRede.semContato;
      } else {
        aviso = e.mensagem;
      }
    } finally {
      _atualizando = false;
      notifyListeners();
    }
  }

  bool _vencido(DateTime? quando) =>
      quando == null || DateTime.now().difference(quando) >= intervaloPastas;

  /// Servidor: publica IP e pastas. Outros: leem o servidor. No máximo a cada
  /// [intervaloPastas]; uma falha aqui não muda a situação da rede.
  Future<void> _pastas(String token, String id, EstadoAparelho e) async {
    try {
      if (e.compartilhaPastas && lerMinhasPastas != null) {
        if (_vencido(_ultimaPublicacao)) {
          final m = await lerMinhasPastas!();
          minhasPastas = m.pastas;
          await api!.publicarPastas(
              token: token, rustdeskId: id, ipLan: m.ip, pastas: m.pastas);
          _ultimaPublicacao = DateTime.now();
        }
      } else if (e.naRede && !e.compartilhaPastas && _vencido(_ultimaLeitura)) {
        await _lerPastas(token, id);
      }
    } catch (_) {
      // Tenta de novo na próxima volta.
    }
  }

  /// Na rede: gera e aplica a senha do acesso master uma vez, guarda no
  /// cadastro e marca. Depois só avisa quando o serviço liga ou desliga.
  /// Uma falha aqui não muda a situação da rede; tenta de novo na volta
  /// seguinte, com a mesma senha se ela já foi aplicada.
  Future<void> _acessoMaster(String token, String id, EstadoAparelho e) async {
    final aplicar = aplicarAcessoMaster;
    final lerMarca = lerMarcaAcesso;
    final gravarMarca = gravarMarcaAcesso;
    if (aplicar == null || lerMarca == null || gravarMarca == null) return;
    try {
      final marca = await lerMarca();
      final redeId = e.redeId;
      if (redeId == null) {
        if (marca.isNotEmpty) await gravarMarca('');
        acessoMasterAtivo = false;
        _senhaPendente = null;
        _servicoInformado = null;
        _servicoAnterior = null;
        return;
      }
      final servico = await (servicoAtivo?.call() ?? Future.value(false));
      // A marca guarda a rede e se a senha foi aplicada com o serviço ativo
      // ("r1|s") ou sem ele ("r1|n"; marca antiga "r1" conta como sem).
      // Sem o serviço, a senha fica só na configuração do app; quando o
      // serviço liga (ou religa nesta execução), ele não tem essa senha:
      // troca e publica de novo para o master não ficar com uma senha que o
      // computador não aceita.
      final partes = marca.split('|');
      final marcadaComServico = partes.length > 1 && partes[1] == 's';
      final serviceLigou =
          servico && (!marcadaComServico || _servicoAnterior == false);
      _servicoAnterior = servico;
      if (serviceLigou && marcadaComServico && partes.first == redeId) {
        // Se a troca falhar nesta volta, a marca já diz "sem serviço" e a
        // próxima volta tenta de novo.
        await gravarMarca('$redeId|n');
      }
      if (partes.first != redeId || serviceLigou) {
        var senha = _senhaPendente;
        if (senha == null) {
          final nova = gerarSenha();
          if (await aplicar(nova) != null) return;
          _senhaPendente = senha = nova;
        }
        await api!.informarAcesso(
            token: token, rustdeskId: id, senha: senha, servico: servico);
        await gravarMarca('$redeId|${servico ? 's' : 'n'}');
        _senhaPendente = null;
        _servicoInformado = servico;
      } else if (_servicoInformado != servico) {
        await api!.informarAcesso(
            token: token, rustdeskId: id, senha: null, servico: servico);
        _servicoInformado = servico;
      }
      acessoMasterAtivo = true;
    } catch (_) {
      // Tenta de novo na próxima volta.
    }
  }

  /// Master logado: a senha para entrar num computador da rede que já
  /// liberou o acesso. Null para qualquer outro caso (aí o OMNIA pede a
  /// senha como sempre).
  Future<String?> senhaParaConectar(String rustdeskId) async {
    final d = painel?.noId(rustdeskId.replaceAll(' ', ''));
    if (master == null || d == null || !d.acessoMaster) return null;
    try {
      return await _comMaster((s) => api!.senhaDe(s, d.rustdeskId));
    } on OmniaRedeErro {
      return null;
    }
  }

  /// Master: a senha de um computador, para usar de outro aparelho.
  /// Devolve (senha, null) ou (null, mensagem).
  Future<(String?, String?)> verSenha(String rustdeskId) async {
    try {
      return (await _comMaster((s) => api!.senhaDe(s, rustdeskId)), null);
    } on OmniaRedeErro catch (e) {
      return (null, e.mensagem);
    }
  }

  Future<void> _lerPastas(String token, String id) async {
    pastasDaRede = await api!.pastasDaRede(token: token, rustdeskId: id);
    _ultimaLeitura = DateTime.now();
    final p = pastasDaRede;
    if (p != null && p.servidorId.isNotEmpty) {
      aoConhecerServidor?.call(p.servidorId, p.ipLan);
    }
  }

  /// Lê agora o servidor das pastas (para a janela "Arquivos do servidor").
  /// Devolve null ou a mensagem de erro.
  Future<String?> carregarPastas() async {
    final token = _token;
    if (api == null || token == null) return mensagemErro('sem_contato');
    try {
      await _lerPastas(token, meuRustdeskId());
      return null;
    } on OmniaRedeErro catch (e) {
      return e.mensagem;
    } finally {
      notifyListeners();
    }
  }

  /// Aceita ou recusa um convite. Devolve null ou a mensagem de erro.
  Future<String?> responder(Convite c, bool aceitar) async {
    final token = _token;
    if (api == null || token == null) return mensagemErro('sem_contato');
    ocupado = true;
    notifyListeners();
    try {
      final e = await api!.responderConvite(
          token: token,
          rustdeskId: meuRustdeskId(),
          conviteId: c.id,
          aceitar: aceitar);
      estado = e;
      fase = e.naRede ? FaseRede.naRede : FaseRede.semRede;
      return null;
    } on OmniaRedeErro catch (e) {
      return e.mensagem;
    } finally {
      ocupado = false;
      notifyListeners();
    }
  }

  /// Cria a rede (este computador vira o do master) e já entra como master.
  Future<String?> criarRede({
    required String nomeRede,
    required String usuario,
    required String nome,
    required String senha,
    required bool lembrar,
  }) async {
    final token = _token;
    if (api == null || token == null) return mensagemErro('sem_contato');
    ocupado = true;
    notifyListeners();
    try {
      final u = normalizarUsuario(usuario);
      await api!.criarRede(
          token: token,
          rustdeskId: meuRustdeskId(),
          nomeRede: nomeRede.trim(),
          usuario: u,
          nome: nome.trim(),
          senha: senha.trim());
      estado = await api!.meuEstado(token: token, rustdeskId: meuRustdeskId());
      fase = estado!.naRede ? FaseRede.naRede : FaseRede.semRede;
      return await _entrar(u, senha.trim(), lembrar);
    } on OmniaRedeErro catch (e) {
      return e.mensagem;
    } finally {
      ocupado = false;
      notifyListeners();
    }
  }

  Future<String?> entrarMaster(String usuario, String senha,
      {required bool lembrar}) async {
    ocupado = true;
    notifyListeners();
    try {
      return await _entrar(normalizarUsuario(usuario), senha.trim(), lembrar);
    } finally {
      ocupado = false;
      notifyListeners();
    }
  }

  Future<String?> _entrar(String usuario, String senha, bool lembrar) async {
    final redeId = estado?.redeId;
    if (api == null) return mensagemErro('sem_contato');
    if (redeId == null) return 'Este computador ainda não está numa rede.';
    try {
      master =
          await api!.entrar(usuario: usuario, senha: senha, redeId: redeId);
      _lembrar = lembrar;
      await gravarRefreshMaster(lembrar ? master!.refreshToken : null);
      aviso = null;
      await atualizarPainel();
      return null;
    } on OmniaRedeErro catch (e) {
      return e.mensagem;
    }
  }

  Future<void> sairMaster() async {
    master = null;
    painel = null;
    _lembrar = false;
    await gravarRefreshMaster(null);
    notifyListeners();
  }

  /// Roda uma chamada do master. Com a sessão vencida, renova uma vez e
  /// repete; se a renovação falhar, derruba o master e pede o login de novo.
  Future<T> _comMaster<T>(Future<T> Function(SessaoMaster s) f) async {
    final s = master;
    if (api == null || s == null) throw OmniaRedeErro('sessao_expirada');
    try {
      return await f(s);
    } on OmniaRedeErro catch (e) {
      if (e.codigo != 'sessao_expirada') rethrow;
      try {
        final nova = await api!.renovar(s.refreshToken);
        master = nova;
        if (_lembrar) await gravarRefreshMaster(nova.refreshToken);
      } on OmniaRedeErro catch (e2) {
        if (e2.codigo == 'sessao_expirada') {
          master = null;
          painel = null;
          aviso = 'Entre de novo como master.';
          if (_lembrar) await gravarRefreshMaster(null);
          _lembrar = false;
        }
        rethrow;
      }
      return await f(master!);
    }
  }

  Future<void> atualizarPainel() async {
    if (master == null) return;
    try {
      painel = await _comMaster((s) => api!.painel(s));
    } on OmniaRedeErro catch (e) {
      if (e.codigo != 'sessao_expirada') aviso = e.mensagem;
    }
    notifyListeners();
  }

  Future<String?> _acao(Future<void> Function(SessaoMaster s) f) async {
    ocupado = true;
    notifyListeners();
    try {
      await _comMaster(f);
      await atualizarPainel();
      return null;
    } on OmniaRedeErro catch (e) {
      return e.mensagem;
    } finally {
      ocupado = false;
      notifyListeners();
    }
  }

  Future<String?> convidar(String rustdeskId,
          {String? membroId, required bool compartilhaPastas}) =>
      _acao((s) => api!.convidar(s,
          rustdeskId: rustdeskId,
          membroId: membroId,
          compartilhaPastas: compartilhaPastas));

  Future<String?> cancelarConvite(String id) =>
      _acao((s) => api!.cancelarConvite(s, id));

  Future<String?> renomear(String dispositivoId, String apelido) =>
      _acao((s) => api!.renomear(s, dispositivoId, apelido.trim()));

  Future<String?> definirUsuario(String dispositivoId, String? membroId) =>
      _acao((s) => api!.definirUsuario(s, dispositivoId, membroId));

  Future<String?> definirCompartilha(String dispositivoId, bool compartilha) =>
      _acao((s) => api!.definirCompartilha(s, dispositivoId, compartilha));

  Future<String?> liberarId(String rustdeskId) =>
      _acao((s) => api!.liberarId(s, rustdeskId));

  Future<String?> removerAparelho(String dispositivoId) =>
      _acao((s) => api!.removerAparelho(s, dispositivoId));

  Future<String?> criarUsuario(
          {required String usuario,
          required String nome,
          required String nivel,
          required String senha}) =>
      _acao((s) => api!.criarUsuario(s,
          usuario: normalizarUsuario(usuario),
          nome: nome.trim(),
          nivel: nivel,
          senha: senha.trim()));

  Future<String?> editarMembro(String membroId,
          {required String nome, required String nivel}) =>
      _acao((s) =>
          api!.editarMembro(s, membroId, nome: nome.trim(), nivel: nivel));

  Future<String?> trocarSenha(String membroId, String senha) =>
      _acao((s) => api!.trocarSenha(s, membroId, senha.trim()));

  Future<String?> desativarMembro(String membroId) =>
      _acao((s) => api!.desativarMembro(s, membroId));

  SituacaoConvidar situacao(String rustdeskId) {
    final p = painel;
    if (p == null) return SituacaoConvidar.podeConvidar;
    return situacaoConvidar(p, rustdeskId, meuRustdeskId());
  }

  void parar() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    parar();
    super.dispose();
  }
}
