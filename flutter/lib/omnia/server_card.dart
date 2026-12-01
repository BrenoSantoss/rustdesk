// OMNIA: cartão "Servidor da empresa", em destaque no Início (Windows e
// Android). Mostra o anel com os três testes e as ações da intranet.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/intranet.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/widgets/status_ring.dart';

class OmniaServerCard extends StatefulWidget {
  const OmniaServerCard({super.key, this.compact = false});

  /// Versão menor, para o celular.
  final bool compact;

  @override
  State<OmniaServerCard> createState() => _OmniaServerCardState();
}

class _OmniaServerCardState extends State<OmniaServerCard> {
  IntranetView? _view;
  String _message = '';
  bool _busy = false;
  Timer? _timer;

  void _mudouRede() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    OmniaRedeApp.rede.addListener(_mudouRede);
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh());
    Omnia.maybeAutoConnect(context, (msg) {
      if (mounted) setState(() => _message = msg);
      _refresh();
    });
  }

  @override
  void dispose() {
    OmniaRedeApp.rede.removeListener(_mudouRede);
    _timer?.cancel();
    super.dispose();
  }

  /// No próprio servidor das pastas: ele não conecta pasta em si mesmo.
  Widget _cartaoDoServidor(OmniaPalette p) {
    final pastas = OmniaRedeApp.rede.minhasPastas;
    return Container(
      padding: EdgeInsets.all(widget.compact ? 12 : 16),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Servidor da empresa',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: p.text)),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.check_circle, size: 18, color: p.ok),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Este computador compartilha as pastas da rede',
                  style: TextStyle(fontWeight: FontWeight.w500, color: p.ok)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
              pastas.isEmpty
                  ? 'Nenhuma pasta compartilhada encontrada neste Windows.'
                  : 'Pastas: ${pastas.join(', ')}',
              style: TextStyle(fontSize: 12.5, color: p.muted)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: abrirPastasDoServidor,
            icon: const Icon(Icons.folder_shared_outlined, size: 18),
            label: const Text('Abrir as pastas compartilhadas'),
          ),
        ],
      ),
    );
  }

  Future<void> _refresh() async {
    final s = await Omnia.snapshot();
    if (mounted) setState(() => _view = describeIntranet(s));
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
      msg = 'Não deu certo: $e';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = msg;
    });
    _refresh();
  }

  Future<void> _settings() async {
    await Omnia.showSettings();
    _refresh();
  }

  void _openFolder() {
    Process.start('explorer.exe', ['${Omnia.firstDrive}\\']);
  }

  List<Widget> _buttons(IntranetView v) {
    VoidCallback? guard(VoidCallback f) => _busy ? null : f;
    final list = <Widget>[];
    switch (v.primaryAction) {
      case IntranetAction.configure:
        list.add(ElevatedButton.icon(
          onPressed: guard(_settings),
          icon: const Icon(Icons.settings_outlined, size: 18),
          label: const Text('Configurar'),
        ));
        return list;
      case IntranetAction.connectFolder:
        list.add(ElevatedButton.icon(
          onPressed: guard(() => _action(() => Omnia.connectFolders(context))),
          icon: const Icon(Icons.link, size: 18),
          label: const Text('Conectar pasta'),
        ));
        break;
      case IntranetAction.openFolder:
        list.add(ElevatedButton.icon(
          onPressed: guard(_openFolder),
          icon: const Icon(Icons.folder_open_outlined, size: 18),
          label: const Text('Abrir Documentos'),
        ));
        list.add(OutlinedButton.icon(
          onPressed: guard(() => _action(Omnia.disconnectFolders)),
          icon: const Icon(Icons.link_off, size: 18),
          label: const Text('Desconectar pasta'),
        ));
        break;
      case IntranetAction.none:
        break;
    }
    // "Arquivos do servidor": no Windows, as pastas compartilhadas pelo
    // servidor, abertas no Explorador; no celular, a transferência de arquivos.
    list.add(OutlinedButton.icon(
      onPressed: guard(isWindows
          ? abrirPastasDoServidor
          : () => connect(context, Omnia.serverId, isFileTransfer: true)),
      icon: const Icon(Icons.folder_shared_outlined, size: 18),
      label: const Text('Arquivos do servidor'),
    ));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    if (isWindows && OmniaRedeApp.rede.estado?.compartilhaPastas == true) {
      return _cartaoDoServidor(p);
    }
    final v = _view;
    final compact = widget.compact;
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusRing(
            dots: v?.dots ??
                const [DotState.idle, DotState.idle, DotState.idle],
            size: compact ? 56 : 76,
          ),
          SizedBox(width: compact ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text('Servidor da empresa',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.text)),
                  ),
                  IconButton(
                    tooltip: 'Configurar o servidor',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.settings_outlined, size: 20, color: p.muted),
                    onPressed: _busy ? null : _settings,
                  ),
                ]),
                Text(
                  v?.headline ?? 'Verificando a rede...',
                  style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: v == null ? p.muted : dotColor(v.tone, p)),
                ),
                if (v != null) ...[
                  const SizedBox(height: 6),
                  for (final c in v.checks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                              color: dotColor(c.state, p),
                              shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(c.label,
                              style: TextStyle(fontSize: 12.5, color: p.muted)),
                        ),
                      ]),
                    ),
                  if (v.primaryAction == IntranetAction.openFolder)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(children: [
                        Icon(Icons.check_circle, size: 18, color: p.ok),
                        const SizedBox(width: 6),
                        Text('Pasta ${Omnia.firstDrive} conectada',
                            style: TextStyle(
                                fontWeight: FontWeight.w600, color: p.ok)),
                      ]),
                    ),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: _buttons(v)),
                ],
                if (_message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_message,
                        style: TextStyle(fontSize: 12, color: p.muted)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
