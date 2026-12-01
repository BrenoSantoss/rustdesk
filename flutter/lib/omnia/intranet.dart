// OMNIA: intranet da empresa.
//
// O servidor da empresa compartilha pastas pelo Windows (SMB). Este modulo
// liga essas pastas como unidades (ex.: Documentos = A:):
//   - na rede da empresa: direto pelo IP local do servidor;
//   - fora da empresa: por um tunel criptografado do proprio OMNIA ate o
//     servidor (porta local 44445 -> porta 445 do servidor), sem Tailscale.
// Tambem da atalhos para acessar a tela e os arquivos do servidor.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';

export 'package:flutter_hbb/omnia/intranet_state.dart';

const String kOmniaServerId = 'omnia-server-id';
const String kOmniaLanIp = 'omnia-server-lan-ip';
const String kOmniaShares = 'omnia-shares';
const String kOmniaAutoConnect = 'omnia-auto-connect';
const int kOmniaTunnelPort = 44445;

class Omnia {
  static bool _autoConnectDone = false;

  static String _opt(String key) => bind.mainGetLocalOption(key: key).trim();

  static String get serverId => _opt(kOmniaServerId).replaceAll(' ', '');
  static String get lanIp => _opt(kOmniaLanIp);
  static bool get autoConnect => _opt(kOmniaAutoConnect) != 'N';
  static String get sharesText => normalizeShares(_opt(kOmniaShares));

  /// Letra da primeira pasta, por exemplo "A:".
  static String get firstDrive {
    final s = shares;
    return s.isEmpty ? 'A:' : s.values.first;
  }

  /// Foto da situação da intranet para o cartão do servidor.
  static Future<IntranetSnapshot> snapshot() async {
    final configured = serverId.isNotEmpty && lanIp.isNotEmpty;
    final onLan = configured && await isOnCompanyLan();
    final tunnelOpen = configured &&
        !onLan &&
        await portOpen('127.0.0.1', kOmniaTunnelPort,
            timeout: const Duration(milliseconds: 300));
    final folderSupported = Platform.isWindows;
    final folderMapped = folderSupported &&
        await folderCheckWithTimeout(
            Directory('$firstDrive\\').exists(), const Duration(seconds: 2));
    return IntranetSnapshot(
      configured: configured,
      onLan: onLan,
      tunnelOpen: tunnelOpen,
      folderMapped: folderMapped,
      folderSupported: folderSupported,
    );
  }

  /// "Documentos=A:;Outra=O:" -> {Documentos: A:, Outra: O:}
  static Map<String, String> get shares {
    final map = <String, String>{};
    for (final item in sharesText.split(';')) {
      final parts = item.split('=');
      if (parts.length != 2) continue;
      final name = parts[0].trim();
      var letter = parts[1].trim().toUpperCase();
      if (name.isEmpty || letter.isEmpty) continue;
      if (!letter.endsWith(':')) letter = '$letter:';
      map[name] = letter;
    }
    return map;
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

  /// The company network is reachable directly when the server's local IP
  /// answers on the file-sharing port.
  static Future<bool> isOnCompanyLan() async {
    final ip = lanIp;
    if (ip.isEmpty) return false;
    return portOpen(ip, 445);
  }

  static Future<ProcessResult> _run(String exe, List<String> args) {
    return Process.run(exe, args, runInShell: false);
  }

  static int _errorCode(ProcessResult r) {
    final text = '${r.stderr}\n${r.stdout}';
    final m = RegExp(r'(\d{2,5})').firstMatch(text);
    return m == null ? -1 : int.parse(m.group(1)!);
  }

  // Windows errors that mean "user or password missing/wrong".
  static const List<int> _loginErrors = [5, 86, 1219, 1244, 1326, 1312, 2202];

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
            Text(
                'Digite o usuário e a senha do Windows do servidor (os mesmos usados para abrir as pastas compartilhadas). '
                'O Windows guarda o login com segurança neste computador.'),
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
          dialogButton('OK', onPressed: submit),
        ],
        onSubmit: submit,
        onCancel: () => close(),
      );
    });
  }

  /// Maps every configured share as a drive letter. Returns a message for
  /// the user.
  static Future<String> connectFolders(BuildContext context) async {
    if (!isWindows) {
      return 'Unidades de rede só no Windows. No celular, use "Arquivos do servidor".';
    }
    final map = shares;
    if (map.isEmpty) return 'Nenhuma pasta configurada.';
    final onLan = await isOnCompanyLan();
    late String host;
    final extra = <String>[];
    if (onLan) {
      host = lanIp;
      extra.add('/persistent:yes');
    } else {
      final id = serverId;
      if (id.isEmpty) {
        return 'Configure o ID do servidor (botão de engrenagem).';
      }
      if (!await portOpen('127.0.0.1', kOmniaTunnelPort,
          timeout: const Duration(milliseconds: 500))) {
        await connect(context, id, isTcpTunneling: true);
        var ok = false;
        for (var i = 0; i < 40 && !ok; i++) {
          await Future.delayed(const Duration(seconds: 1));
          ok = await portOpen('127.0.0.1', kOmniaTunnelPort,
              timeout: const Duration(milliseconds: 500));
        }
        if (!ok) {
          return 'O túnel até o servidor não abriu. Confira se o servidor está ligado e com o OMNIA aberto.';
        }
      }
      host = '127.0.0.1';
      extra.addAll(['/TCPPORT:$kOmniaTunnelPort', '/persistent:no']);
    }

    final done = <String>[];
    final failed = <String>[];
    var askedLogin = false;
    for (final entry in map.entries) {
      final unc = '\\\\$host\\${entry.key}';
      final letter = entry.value;
      await _run('net', ['use', letter, '/delete', '/y']);
      var r = await _run('net', ['use', letter, unc, ...extra]);
      if (r.exitCode != 0 &&
          _loginErrors.contains(_errorCode(r)) &&
          !askedLogin) {
        askedLogin = true;
        final login = await _askLogin(host);
        if (login != null && login[0].isNotEmpty) {
          await _run('cmdkey', ['/delete:$host']);
          await _run(
              'cmdkey', ['/add:$host', '/user:${login[0]}', '/pass:${login[1]}']);
          r = await _run('net', ['use', letter, unc, ...extra]);
        }
      }
      if (r.exitCode == 0) {
        done.add('$letter ${entry.key}');
      } else {
        failed.add('${entry.key} (erro ${_errorCode(r)})');
      }
    }
    final via = onLan ? 'rede local da empresa' : 'túnel seguro (fora da empresa)';
    if (failed.isEmpty) return 'Pastas conectadas pela $via: ${done.join(', ')}';
    if (done.isEmpty) return 'Não conectou: ${failed.join(', ')}';
    return 'Conectadas: ${done.join(', ')}. Falharam: ${failed.join(', ')}';
  }

  static Future<String> disconnectFolders() async {
    if (!isWindows) return '';
    for (final letter in shares.values) {
      await _run('net', ['use', letter, '/delete', '/y']);
    }
    return 'Pastas desconectadas.';
  }

  /// Connects the folders once per app start, when enabled.
  static void maybeAutoConnect(BuildContext context, void Function(String) onDone) {
    if (_autoConnectDone || !isWindows || !autoConnect) return;
    if (serverId.isEmpty && lanIp.isEmpty) return;
    _autoConnectDone = true;
    Future.delayed(const Duration(seconds: 3), () async {
      if (!context.mounted) return;
      onDone(await connectFolders(context));
    });
  }

  static Future<void> showSettings() async {
    final id = TextEditingController(text: serverId);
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
        title: const Text('Servidor da empresa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: id,
              decoration: const InputDecoration(
                  labelText: 'ID OMNIA do servidor',
                  helperText: 'Aparece na tela inicial do OMNIA no servidor'),
            ),
            TextField(
              controller: ip,
              decoration: const InputDecoration(
                  labelText: 'IP do servidor na rede da empresa',
                  helperText: 'Ex.: 192.168.0.10 (usado quando você está na empresa)'),
            ),
            if (isWindows)
              TextField(
                controller: sh,
                decoration: const InputDecoration(
                    labelText: 'Pastas e letras',
                    helperText: 'Formato: Documentos=A:'),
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

/// Card shown at the top of the connection page.
class OmniaIntranetCard extends StatefulWidget {
  const OmniaIntranetCard({Key? key}) : super(key: key);

  @override
  State<OmniaIntranetCard> createState() => _OmniaIntranetCardState();
}

class _OmniaIntranetCardState extends State<OmniaIntranetCard> {
  static const Color navy = Color(0xFF0B1F3A);
  static const Color gold = Color(0xFFC9A227);

  String _where = 'Verificando a rede...';
  String _message = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    Omnia.maybeAutoConnect(context, (msg) {
      if (mounted) setState(() => _message = msg);
    });
  }

  Future<void> _refresh() async {
    String where;
    if (Omnia.serverId.isEmpty && Omnia.lanIp.isEmpty) {
      where = 'Servidor não configurado: toque na engrenagem.';
    } else if (await Omnia.isOnCompanyLan()) {
      where = 'Você está na rede da empresa.';
    } else {
      where = 'Fora da empresa: acesso pelo túnel seguro do OMNIA.';
    }
    if (mounted) setState(() => _where = where);
  }

  Future<void> _action(Future<String> Function() run) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'Aguarde...';
    });
    String msg;
    try {
      msg = await run();
    } catch (e) {
      msg = 'Erro: $e';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = msg;
    });
    _refresh();
  }

  void _needServer(void Function(String id) go) {
    final id = Omnia.serverId;
    if (id.isEmpty) {
      Omnia.showSettings().then((_) => _refresh());
    } else {
      go(id);
    }
  }

  Widget _button(String text, IconData icon, VoidCallback? onPressed,
      {bool primary = false}) {
    final style = primary
        ? ElevatedButton.styleFrom(
            backgroundColor: navy, foregroundColor: Colors.white)
        : OutlinedButton.styleFrom(foregroundColor: navy);
    final child = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 18),
      const SizedBox(width: 6),
      Text(text),
    ]);
    return primary
        ? ElevatedButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(top: 12, right: 12, bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF13233D) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: gold, width: 1.2),
        boxShadow: const [
          BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.lan, color: gold),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('INTRANET DA EMPRESA',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                          color: dark ? Colors.white : navy)),
                  Text(_where, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Configurar servidor',
              icon: const Icon(Icons.settings),
              onPressed: () => Omnia.showSettings().then((_) => _refresh()),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _button('Acessar servidor', Icons.desktop_windows,
                _busy ? null : () => _needServer((id) => connect(context, id)),
                primary: true),
            _button(
                'Arquivos do servidor',
                Icons.folder_open,
                _busy
                    ? null
                    : () => _needServer(
                        (id) => connect(context, id, isFileTransfer: true))),
            if (isWindows)
              _button('Conectar pastas', Icons.drive_file_move_outline,
                  _busy ? null : () => _action(() => Omnia.connectFolders(context))),
            if (isWindows)
              _button('Desconectar pastas', Icons.link_off,
                  _busy ? null : () => _action(Omnia.disconnectFolders)),
          ]),
          if (_message.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_message, style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
