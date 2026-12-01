// OMNIA: página Arquivos do Windows: a pasta Documentos e a transferência
// de arquivos com o servidor.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/intranet.dart';
import 'package:flutter_hbb/omnia/palette.dart';

class OmniaArquivosPage extends StatefulWidget {
  const OmniaArquivosPage({super.key});

  @override
  State<OmniaArquivosPage> createState() => _OmniaArquivosPageState();
}

class _OmniaArquivosPageState extends State<OmniaArquivosPage> {
  IntranetSnapshot? _snap;
  String _message = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final s = await Omnia.snapshot();
    if (mounted) setState(() => _snap = s);
  }

  Future<void> _connectFolder() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'Aguarde...';
    });
    final msg = await Omnia.connectFolders(context);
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

  Widget _card(BuildContext context, List<Widget> children) {
    final p = OmniaPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final s = _snap;
    final configured = s?.configured ?? false;
    final mapped = s?.folderMapped ?? false;
    final drive = Omnia.firstDrive;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (Platform.isWindows)
          _card(context, [
            Row(children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: OmniaPalette.light.text,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(drive,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: p.driveText)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Documentos ($drive)',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: p.text)),
                    Text(
                      s == null
                          ? 'Verificando...'
                          : (mapped ? 'Conectada' : 'Não conectada'),
                      style: TextStyle(color: mapped ? p.ok : p.muted),
                    ),
                  ],
                ),
              ),
              if (s != null)
                mapped
                    ? ElevatedButton.icon(
                        onPressed: () =>
                            Process.start('explorer.exe', ['$drive\\']),
                        icon: const Icon(Icons.folder_open_outlined, size: 18),
                        label: const Text('Abrir'),
                      )
                    : ElevatedButton.icon(
                        onPressed: _busy
                            ? null
                            : (configured ? _connectFolder : _settings),
                        icon: Icon(
                            configured ? Icons.link : Icons.settings_outlined,
                            size: 18),
                        label:
                            Text(configured ? 'Conectar pasta' : 'Configurar'),
                      ),
            ]),
            if (_message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message,
                    style: TextStyle(fontSize: 12, color: p.muted)),
              ),
          ]),
        _card(context, [
          Text('Transferir arquivos com o servidor',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: p.text)),
          const SizedBox(height: 4),
          Text('Abre as pastas do servidor numa janela para baixar e enviar arquivos.',
              style: TextStyle(color: p.muted)),
          const SizedBox(height: 12),
          configured
              ? OutlinedButton.icon(
                  onPressed: () =>
                      connect(context, Omnia.serverId, isFileTransfer: true),
                  icon: const Icon(Icons.drive_folder_upload_outlined, size: 18),
                  label: const Text('Transferir arquivos com o servidor'),
                )
              : ElevatedButton.icon(
                  onPressed: _settings,
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('Configurar'),
                ),
        ]),
      ],
    );
  }
}
