// OMNIA: pastas da empresa.
//
// O servidor da empresa compartilha pastas pelo Windows (SMB). Dentro de uma
// rede OMNIA o servidor publica o nome, o IP e a lista das pastas; os outros
// computadores ligam TODAS como unidades, sem perguntar pasta, letra ou porta:
//   - na empresa: \\NOME-DO-SERVIDOR\pasta (usa o login do Windows já
//     guardado), ou pelo IP;
//   - fora da empresa: por um túnel do próprio OMNIA até o servidor (porta
//     local 44445 -> 445 do servidor).
// Quem não está numa rede ainda pode configurar à mão (showSettings).

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/rede/compartilhamentos_windows.dart';
import 'package:flutter_hbb/omnia/rede/pastas_auto.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart' show caminhoPasta;
import 'package:flutter_hbb/utils/multi_window_manager.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';

export 'package:flutter_hbb/omnia/intranet_state.dart';

const String kOmniaServerId = 'omnia-server-id';
const String kOmniaLanIp = 'omnia-server-lan-ip';
const String kOmniaShares = 'omnia-shares';
const String kOmniaAutoConnect = 'omnia-auto-connect';
const int kOmniaTunnelPort = 44445;

/// De onde vêm as pastas: do servidor da rede ou da configuração manual.
class FonteDasPastas {
  const FonteDasPastas({
    required this.serverId,
    required this.host,
    required this.ip,
    required this.pastas,
    required this.daRede,
  });

  final String serverId;

  /// Nome do Windows do servidor (vazio na configuração manual).
  final String host;
  final String ip;
  final List<String> pastas;
  final bool daRede;
}

/// Situação de uma pasta neste computador.
class SituacaoPasta {
  const SituacaoPasta(this.pasta, this.letra, this.ligada, [this.erro = '']);

  final String pasta;
  final String? letra;
  final bool ligada;
  final String erro;
}

class Omnia {
  static DateTime? _ultimaTentativaAuto;
  static bool _autoFeito = false;

  /// Última situação conhecida de cada pasta (o cartão mostra a lista).
  static List<SituacaoPasta> pastas = const [];

  static String _opt(String key) => bind.mainGetLocalOption(key: key).trim();

  static String get serverId {
    final daRede = OmniaRedeApp.rede.pastasDaRede?.servidorId ?? '';
    return daRede.isNotEmpty
        ? daRede
        : _opt(kOmniaServerId).replaceAll(' ', '');
  }

  static String get lanIp => _opt(kOmniaLanIp);
  static bool get autoConnect => _opt(kOmniaAutoConnect) != 'N';
  static String get sharesText => normalizeShares(_opt(kOmniaShares));
  static Map<String, String> get letrasSalvas =>
      lerLetrasSalvas(_opt(kOmniaShares));

  /// Este computador está numa rede OMNIA.
  static bool get naRede => OmniaRedeApp.rede.estado?.naRede == true;

  /// Este computador é o que compartilha as pastas da rede.
  static bool get souOServidor =>
      OmniaRedeApp.rede.estado?.compartilhaPastas == true;

  /// O servidor das pastas: o da rede (automático) ou, fora de uma rede, o
  /// configurado à mão. Null = ainda não há de onde ligar.
  static FonteDasPastas? get fonte {
    final r = OmniaRedeApp.rede.pastasDaRede;
    if (r != null && r.pastas.isNotEmpty) {
      return FonteDasPastas(
          serverId: r.servidorId,
          host: r.host,
          ip: r.ipLan,
          pastas: r.pastas,
          daRede: true);
    }
    if (naRede) return null;
    final id = _opt(kOmniaServerId).replaceAll(' ', '');
    if (id.isEmpty && lanIp.isEmpty) return null;
    return FonteDasPastas(
        serverId: id,
        host: '',
        ip: lanIp,
        pastas: lerLetrasSalvas(sharesText).keys.toList(),
        daRede: false);
  }

  static bool? _ultimoOnline;
  static String _ultimoOnlineId = '';
  static int _consultas = 0;

  /// O servidor [id] está ligado na internet? Pergunta ao servidor público
  /// de encontro (a mesma consulta que pinta os computadores de verde).
  /// Sem resposta no [limite], vale a última conhecida desse ID (ou null).
  static Future<bool?> servidorOnline(String id,
      {Duration limite = const Duration(seconds: 4)}) async {
    final alvo = id.replaceAll(' ', '');
    if (alvo.isEmpty) return null;
    if (alvo != _ultimoOnlineId) {
      _ultimoOnlineId = alvo;
      _ultimoOnline = null;
    }
    const evento = 'callback_query_onlines';
    final nome = 'OmniaServidor${_consultas++}';
    final resposta = Completer<bool?>();
    platformFFI.registerEventHandler(evento, nome, (evt) async {
      final v = onlineNoEvento(evt, alvo);
      if (v != null && !resposta.isCompleted) resposta.complete(v);
    });
    try {
      await bind.queryOnlines(ids: [alvo]);
      final r = await resposta.future.timeout(limite, onTimeout: () => null);
      if (r != null) _ultimoOnline = r;
      return r ?? _ultimoOnline;
    } catch (_) {
      return _ultimoOnline;
    } finally {
      platformFFI.unregisterEventHandler(evento, nome);
    }
  }

  /// Foto da situação para o cartão do servidor e a página Arquivos.
  static Future<IntranetSnapshot> snapshot() async {
    final f = fonte;
    final configured = f != null && f.pastas.isNotEmpty;
    final host = configured ? await _hostAlcancavel(f) : null;
    final onLan = host != null;
    final tunnelOpen = configured &&
        !onLan &&
        await portOpen('127.0.0.1', kOmniaTunnelPort,
            timeout: const Duration(milliseconds: 300));
    // Sem rede da empresa nem intranet: o servidor está ligado na internet?
    final serverOnline = configured && !onLan && !tunnelOpen
        ? await servidorOnline(f.serverId)
        : null;
    final folderSupported = Platform.isWindows;
    if (configured && folderSupported) {
      pastas = await _situacaoAtual(f);
    } else {
      pastas = const [];
    }
    return IntranetSnapshot(
      configured: configured,
      onLan: onLan,
      tunnelOpen: tunnelOpen,
      folderMapped: pastas.isNotEmpty && pastas.every((p) => p.ligada),
      folderSupported: folderSupported,
      inNetwork: naRede,
      serverOnline: serverOnline,
    );
  }

  static final Map<String, bool> _ultimaVista = {};

  /// Confere cada pasta na letra salva, em paralelo e com limite de tempo
  /// (vale a última situação se a unidade demorar, para não piscar).
  static Future<List<SituacaoPasta>> _situacaoAtual(FonteDasPastas f) async {
    final salvas = letrasSalvas;
    return Future.wait(f.pastas.map((pasta) async {
      final letra = salvas[pasta];
      if (letra == null) return SituacaoPasta(pasta, null, false);
      final ok = await folderCheckWithTimeout(
          Directory('$letra\\').exists(), const Duration(milliseconds: 1500),
          previous: _ultimaVista[pasta]);
      _ultimaVista[pasta] = ok;
      return SituacaoPasta(pasta, letra, ok);
    }));
  }

  /// True when [id] is the company server: its port-forward window must
  /// carry the folder tunnel.
  static bool isServerTunnel(String id) {
    final sid = serverId;
    return isWindows && sid.isNotEmpty && id.replaceAll(' ', '') == sid;
  }

  static Future<bool> portOpen(String host, int port,
      {Duration timeout = const Duration(milliseconds: 1500)}) async {
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// O primeiro nome do servidor que responde no compartilhamento (445):
  /// o nome do Windows antes, depois o IP. Null = fora da empresa.
  static Future<String?> _hostAlcancavel(FonteDasPastas f) async {
    for (final h in hostsDoServidor(f.host, f.ip)) {
      if (await portOpen(h, 445, timeout: const Duration(milliseconds: 1200))) {
        return h;
      }
    }
    return null;
  }

  static Future<ProcessResult> _run(String exe, List<String> args) {
    return Process.run(exe, args, runInShell: false);
  }

  static int _errorCode(ProcessResult r) {
    final text = '${r.stderr}\n${r.stdout}';
    final c = codigoDoNetUse(text);
    if (c >= 0) return c;
    final m = RegExp(r'(\d{2,5})').firstMatch(text);
    return m == null ? -1 : int.parse(m.group(1)!);
  }

  /// O túnel das pastas roda numa janela que nunca aparece. Esconde de novo
  /// por garantia (ela pode ter sido reaproveitada de uma sessão visível).
  static Future<void> _esconderTunel() async {
    for (final id in rustDeskWinManager.janelasDoTipo(WindowType.PortForward)) {
      try {
        await WindowController.fromWindowId(id).hide();
      } catch (_) {}
    }
  }

  /// Fecha o túnel (desconectar, ou falha que deixaria uma sessão invisível).
  static Future<void> _fecharTunel() async {
    for (final id in rustDeskWinManager.janelasDoTipo(WindowType.PortForward)) {
      try {
        await WindowController.fromWindowId(id).close();
      } catch (_) {}
    }
  }

  /// As pastas já ligaram pela intranet uma vez: dá para religar sozinho ao
  /// abrir, mesmo fora da empresa.
  static const String _kTunelJaFuncionou = 'omnia-tunel-ok';

  static Future<List<String>?> _askLogin(String host) async {
    final user = TextEditingController();
    final pass = TextEditingController();
    return gFFI.dialogManager.show<List<String>>((setState, close, context) {
      submit() => close([user.text.trim(), pass.text]);
      return CustomAlertDialog(
        title: const Text('Login do servidor'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Digite o usuário e a senha do Windows do servidor, os mesmos '
                'que você usa para abrir as pastas na empresa. O Windows guarda '
                'o login neste computador e não pergunta de novo.'),
            const SizedBox(height: 12),
            TextField(
              controller: user,
              autofocus: true,
              decoration: const InputDecoration(
                  labelText: 'Usuário (ex.: svc-servidor\\joao)'),
            ),
            TextField(
              controller: pass,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Senha'),
              onSubmitted: (_) => submit(),
            ),
          ],
        ),
        actions: [
          dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
          dialogButton('Entrar', onPressed: submit),
        ],
        onSubmit: submit,
        onCancel: () => close(),
      );
    });
  }

  /// Liga TODAS as pastas do servidor, cada uma numa letra (reaproveita a
  /// que já estiver ligada). Devolve '' se todas ligaram, ou a mensagem.
  /// [abrirDepois]: abre "Este Computador" no Explorador quando alguma
  /// pasta ligou (o botão faz isso; a conexão automática ao abrir, não).
  static Future<String> connectFolders(BuildContext context,
      {bool abrirDepois = false}) async {
    if (!isWindows) {
      return 'Unidades de rede só no Windows. No celular, use "Arquivos do servidor".';
    }
    final f = fonte;
    if (f == null || f.pastas.isEmpty) {
      return naRede
          ? 'O servidor das pastas ainda não apareceu na rede.'
          : 'Configure o servidor das pastas.';
    }
    var host = await _hostAlcancavel(f);
    final extra = <String>[];
    if (host != null) {
      extra.add('/persistent:yes');
    } else {
      if (f.serverId.isEmpty) return 'O servidor das pastas não respondeu.';
      if (!context.mounted) return '';
      if (!await _garantirTunel(context, f.serverId)) return _kTunelNaoAbriu;
      host = '127.0.0.1';
      extra.addAll(['/TCPPORT:$kOmniaTunnelPort', '/persistent:no']);
    }

    final netUse = (await _run('net', ['use'])).stdout.toString();
    final plano = planejarLetras(
      pastas: f.pastas,
      hosts: [host, ...hostsDoServidor(f.host, f.ip)],
      mapeadas: letrasMapeadas(netUse),
      salvas: letrasSalvas,
      ocupadas: letrasEmUso(),
    );

    final resultado = <SituacaoPasta>[];
    var pediuLogin = false;
    for (final p in plano) {
      final letra = p.letra;
      if (letra == null) {
        resultado.add(SituacaoPasta(p.pasta, null, false, 'sem letra livre'));
        continue;
      }
      if (p.jaLigada &&
          await folderCheckWithTimeout(
              Directory('$letra\\').exists(), const Duration(seconds: 2),
              previous: true)) {
        resultado.add(SituacaoPasta(p.pasta, letra, true));
        continue;
      }
      final unc = caminhoPasta(host, p.pasta);
      await _run('net', ['use', letra, '/delete', '/y']);
      var r = await _run('net', ['use', letra, unc, ...extra]);
      if (r.exitCode != 0 && precisaDeLogin(_errorCode(r)) && !pediuLogin) {
        pediuLogin = true;
        final login = await _askLogin(host);
        if (login != null && login[0].isNotEmpty) {
          await _run('cmdkey', ['/delete:$host']);
          await _run('cmdkey',
              ['/add:$host', '/user:${login[0]}', '/pass:${login[1]}']);
          r = await _run('net', ['use', letra, unc, ...extra]);
        }
      }
      final codigo = r.exitCode == 0 ? 0 : _errorCode(r);
      resultado.add(r.exitCode == 0
          ? SituacaoPasta(p.pasta, letra, true)
          : SituacaoPasta(
              p.pasta,
              letra,
              false,
              precisaDeLogin(codigo)
                  ? 'falta o login do servidor'
                  : 'erro $codigo'));
    }
    pastas = resultado;
    for (final s in resultado) {
      _ultimaVista[s.pasta] = s.ligada;
    }
    await bind.mainSetLocalOption(
        key: kOmniaShares, value: textoDasLetras(plano));

    if (resultado.any((s) => s.ligada)) {
      if (host == '127.0.0.1') {
        await _esconderTunel();
        await bind.mainSetLocalOption(key: _kTunelJaFuncionou, value: 'Y');
      }
      if (abrirDepois) {
        await Process.start('explorer.exe', ['shell:MyComputerFolder']);
      }
    }

    final falhas = resultado.where((s) => !s.ligada).toList();
    if (falhas.isEmpty) return '';
    if (falhas.length == resultado.length) {
      if (host == '127.0.0.1') await _fecharTunel();
      return 'Nenhuma pasta conectou (${falhas.first.erro}).';
    }
    return 'Não conectou: ${falhas.map((s) => s.pasta).join(', ')}.';
  }

  static const String _kTunelNaoAbriu =
      'Não deu para alcançar o servidor pela intranet. Confira se ele está ligado.';

  /// Abre o túnel das pastas até o servidor, se ainda não estiver aberto.
  static Future<bool> _garantirTunel(BuildContext context, String id) async {
    if (await portOpen('127.0.0.1', kOmniaTunnelPort,
        timeout: const Duration(milliseconds: 500))) {
      return true;
    }
    if (!context.mounted) return false;
    // Sem janela: o túnel é por trás; a pessoa só vê as pastas.
    await connect(context, id, isTcpTunneling: true, tunelEscondido: true);
    for (var i = 0; i < 40; i++) {
      await Future.delayed(const Duration(seconds: 1));
      if (await portOpen('127.0.0.1', kOmniaTunnelPort,
          timeout: const Duration(milliseconds: 500))) {
        return true;
      }
    }
    return false;
  }

  /// Abre no Explorador uma pasta do servidor: pela letra, se ligada; na
  /// empresa, pelo nome do servidor; fora, pelo túnel. No próprio servidor,
  /// abre a pasta dele. Devolve null ou a mensagem.
  static Future<String?> abrirPasta(BuildContext context, String pasta,
      {String ipLan = '', bool souOServidor = false}) async {
    if (!isWindows) {
      return 'Abrir pelo Explorador só no Windows. No celular, use a aba Arquivos.';
    }
    if (souOServidor) {
      await Process.start('explorer.exe', [caminhoPasta('localhost', pasta)]);
      return null;
    }
    final letra = letrasSalvas[pasta];
    if (letra != null &&
        await folderCheckWithTimeout(
            Directory('$letra\\').exists(), const Duration(seconds: 2))) {
      await Process.start('explorer.exe', ['$letra\\']);
      return null;
    }
    final f = fonte;
    if (f == null) return 'O servidor das pastas ainda não está na rede.';
    final host = await _hostAlcancavel(FonteDasPastas(
        serverId: f.serverId,
        host: f.host,
        ip: ipLan.isNotEmpty ? ipLan : f.ip,
        pastas: f.pastas,
        daRede: f.daRede));
    if (host != null) {
      await Process.start('explorer.exe', [caminhoPasta(host, pasta)]);
      return null;
    }
    if (!context.mounted) return null;
    final msg = await connectFolders(context);
    final nova = letrasSalvas[pasta];
    if (msg.isEmpty && nova != null) {
      await Process.start('explorer.exe', ['$nova\\']);
      return null;
    }
    return msg.isEmpty ? 'Não abriu "$pasta".' : msg;
  }

  static Future<void> abrirLetra(String letra) =>
      Process.start('explorer.exe', ['$letra\\']);

  static Future<String> disconnectFolders() async {
    if (!isWindows) return '';
    for (final letra in letrasSalvas.values) {
      await _run('net', ['use', letra, '/delete', '/y']);
    }
    _ultimaVista.clear();
    await _fecharTunel();
    return 'Pastas desconectadas.';
  }

  /// Liga as pastas sozinho ao abrir o OMNIA: na empresa, sempre; fora dela,
  /// pela intranet (sem janela), depois que isso já funcionou uma vez (o
  /// login do Windows do servidor já está guardado). Tenta de novo a cada
  /// 2 minutos até ligar uma vez.
  static void maybeAutoConnect(
      BuildContext context, void Function(String) onDone) {
    if (_autoFeito || !isWindows || !autoConnect || souOServidor) return;
    final f = fonte;
    if (f == null || f.pastas.isEmpty) return;
    final agora = DateTime.now();
    final ultima = _ultimaTentativaAuto;
    if (ultima != null && agora.difference(ultima).inMinutes < 2) return;
    _ultimaTentativaAuto = agora;
    Future.delayed(const Duration(seconds: 2), () async {
      if (!context.mounted) return;
      final naEmpresa = await _hostAlcancavel(f) != null;
      final pelaIntranet = !naEmpresa &&
          f.serverId.isNotEmpty &&
          _opt(_kTunelJaFuncionou) == 'Y' &&
          OmniaRedeApp.rede.masterLogado;
      if (!naEmpresa && !pelaIntranet) return;
      _autoFeito = true;
      if (!context.mounted) return;
      onDone(await connectFolders(context));
    });
  }

  /// Configuração manual, só para quem não está numa rede OMNIA.
  static Future<void> showSettings() async {
    final id = TextEditingController(text: _opt(kOmniaServerId));
    final ip = TextEditingController(text: lanIp);
    final sh = TextEditingController(text: sharesText);
    var auto = autoConnect;
    await gFFI.dialogManager.show<bool>((setState, close, context) {
      save() async {
        await bind.mainSetLocalOption(
            key: kOmniaServerId, value: id.text.replaceAll(' ', '').trim());
        await bind.mainSetLocalOption(key: kOmniaLanIp, value: ip.text.trim());
        await bind.mainSetLocalOption(key: kOmniaShares, value: sh.text.trim());
        await bind.mainSetLocalOption(
            key: kOmniaAutoConnect, value: auto ? 'Y' : 'N');
        close(true);
      }

      return CustomAlertDialog(
        title: const Text('Servidor das pastas'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Numa rede OMNIA isto é automático. Use só se este computador não está numa rede.'),
            const SizedBox(height: 8),
            TextField(
              controller: id,
              decoration: const InputDecoration(
                  labelText: 'ID OMNIA do servidor',
                  helperText: 'Aparece no Início do OMNIA do servidor'),
            ),
            TextField(
              controller: ip,
              decoration: const InputDecoration(
                  labelText: 'IP do servidor na empresa',
                  helperText: 'Ex.: 192.168.0.10'),
            ),
            if (isWindows)
              TextField(
                controller: sh,
                decoration: const InputDecoration(
                    labelText: 'Pastas',
                    helperText: 'Ex.: Documentos=Z:;Fortes=Y:'),
              ),
            if (isWindows)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: auto,
                onChanged: (v) => setState(() => auto = v ?? true),
                title: const Text('Conectar as pastas ao abrir o OMNIA'),
              ),
          ],
        ),
        actions: [
          dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
          dialogButton('Salvar', onPressed: save),
        ],
        onSubmit: save,
        onCancel: () => close(),
      );
    });
  }
}
