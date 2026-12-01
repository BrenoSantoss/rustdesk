// OMNIA: liga o controlador da rede ao app (bind e opções).
//
// O token do aparelho fica na opção "omnia-token", que no Windows instalado
// vai para a configuração do serviço. O refresh token do master, só com
// "lembrar", fica na opção local "omnia-master-refresh".

import 'dart:io';

import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/omnia/rede/api.dart';
import 'package:flutter_hbb/omnia/rede/config.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';

const String kOmniaToken = 'omnia-token';
const String kOmniaMasterRefresh = 'omnia-master-refresh';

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
  );

  static String _nomeOriginal() {
    try {
      return Platform.localHostname;
    } catch (_) {
      return '';
    }
  }

  /// Começa uma vez só, mesmo chamado de várias telas.
  static Future<void> iniciar() => _iniciando ??= _iniciar();

  static Future<void> _iniciar() async {
    // O ID pode demorar uns segundos para aparecer logo depois de abrir.
    for (var i = 0; i < 30 && _meuId.isEmpty; i++) {
      _meuId = (await bind.mainGetMyId()).replaceAll(' ', '');
      if (_meuId.isEmpty) await Future.delayed(const Duration(seconds: 1));
    }
    await rede.iniciar();
  }
}
