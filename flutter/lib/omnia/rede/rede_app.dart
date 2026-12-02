// OMNIA: liga o controlador da rede ao app (bind e opções).
//
// O token do aparelho fica na opção "omnia-token", que no Windows instalado
// vai para a configuração do serviço. O refresh token do master, só com
// "lembrar", fica na opção local "omnia-master-refresh".

import 'dart:io';

import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/omnia/access_password_rules.dart';
import 'package:flutter_hbb/omnia/intranet.dart';
import 'package:flutter_hbb/omnia/rede/api.dart';
import 'package:flutter_hbb/omnia/rede/compartilhamentos_windows.dart';
import 'package:flutter_hbb/omnia/rede/config.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';

const String kOmniaToken = 'omnia-token';
const String kOmniaMasterRefresh = 'omnia-master-refresh';
const String kOmniaQualidadeAplicada = 'omnia-qualidade-v1';

/// ID da rede para a qual este computador já liberou o acesso master.
const String kOmniaAcessoMaster = 'omnia-acesso-master';

class OmniaRedeApp {
  static String _meuId = '';
  static Future<void>? _iniciando;

  static final OmniaRede rede = OmniaRede(
    api: kOmniaSupabaseUrl.isEmpty || kOmniaSupabaseAnonKey.isEmpty
        ? null
        : OmniaRedeApi(url: kOmniaSupabaseUrl, anonKey: kOmniaSupabaseAnonKey),
    lerToken: () => bind.mainGetOption(key: kOmniaToken),
    gravarToken: (t) => bind.mainSetOption(key: kOmniaToken, value: t),
    meuRustdeskId: () => _meuId,
    nomeOriginal: _nomeOriginal(),
    tipo: Platform.isAndroid ? 'android' : 'windows',
    lerRefreshMaster: () async =>
        bind.mainGetLocalOption(key: kOmniaMasterRefresh),
    gravarRefreshMaster: (r) =>
        bind.mainSetLocalOption(key: kOmniaMasterRefresh, value: r ?? ''),
    lerMinhasPastas: Platform.isWindows ? _lerMinhasPastas : null,
    aoConhecerServidor: _configurarServidor,
    aplicarAcessoMaster: Platform.isWindows ? _aplicarAcessoMaster : null,
    servicoAtivo: () async =>
        bind.mainIsInstalled() &&
        bind.mainGetOptionSync(key: 'stop-service') != 'Y',
    lerMarcaAcesso: () async => bind.mainGetLocalOption(key: kOmniaAcessoMaster),
    gravarMarcaAcesso: (m) =>
        bind.mainSetLocalOption(key: kOmniaAcessoMaster, value: m),
  );

  /// Grava neste computador a senha do acesso master (gerada pelo OMNIA) e
  /// as opções que liberam tudo para o master.
  static Future<String?> _aplicarAcessoMaster(String senha) => applyMasterAccess(
        password: senha,
        setPermanentPassword: (p) =>
            bind.mainSetPermanentPasswordWithResult(password: p),
        setOption: (k, v) => bind.mainSetOption(key: k, value: v),
      );

  static String _nomeOriginal() {
    try {
      return Platform.localHostname;
    } catch (_) {
      return '';
    }
  }

  static Future<MinhasPastas> _lerMinhasPastas() async =>
      MinhasPastas(ip: await meuIpLan(), pastas: compartilhamentosDoWindows());

  /// O cartão do servidor passa a usar o ID e o IP que o próprio servidor
  /// publicou, no lugar do que foi digitado à mão.
  static void _configurarServidor(String servidorId, String ipLan) {
    if (bind.mainGetLocalOption(key: kOmniaServerId) != servidorId) {
      bind.mainSetLocalOption(key: kOmniaServerId, value: servidorId);
    }
    if (ipLan.isNotEmpty && bind.mainGetLocalOption(key: kOmniaLanIp) != ipLan) {
      bind.mainSetLocalOption(key: kOmniaLanIp, value: ipLan);
    }
  }

  /// Imagem "Ótima" e 60 quadros por segundo como padrão das conexões, uma
  /// vez só; depois vale o que a pessoa escolher nas configurações.
  static Future<void> _qualidadePadrao() async {
    if (bind.mainGetLocalOption(key: kOmniaQualidadeAplicada) == 'Y') return;
    await bind.mainSetUserDefaultOption(key: 'image_quality', value: 'best');
    await bind.mainSetUserDefaultOption(key: 'custom-fps', value: '60');
    await bind.mainSetLocalOption(key: kOmniaQualidadeAplicada, value: 'Y');
  }

  /// Começa uma vez só, mesmo chamado de várias telas.
  static Future<void> iniciar() => _iniciando ??= _iniciar();

  static Future<void> _iniciar() async {
    try {
      await _qualidadePadrao();
    } catch (_) {}
    // O ID pode demorar uns segundos para aparecer logo depois de abrir.
    for (var i = 0; i < 30 && _meuId.isEmpty; i++) {
      _meuId = (await bind.mainGetMyId()).replaceAll(' ', '');
      if (_meuId.isEmpty) await Future.delayed(const Duration(seconds: 1));
    }
    await rede.iniciar();
  }
}
