// OMNIA: página Arquivos do Windows: as pastas da empresa (todas, ligadas
// como unidades) e a transferência de arquivos com o servidor.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/intranet.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/server_card.dart' show pastasNaLista;
import 'package:flutter_hbb/omnia/widgets/inicio_layout.dart'
    show kOmniaLarguraConteudo;
import 'package:flutter_hbb/omnia/widgets/status_hero.dart' show OmniaUnidade;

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

  Future<void> _conectar() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
    });
    final msg = await Omnia.connectFolders(context, abrirDepois: true);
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

  /// Seção sem caixa, como no Início; a linha fina separa uma da outra.
  Widget _card(OmniaPalette p, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: OmniaUi.s5),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final s = _snap;
    final configured = s?.configured ?? false;
    final todas = s?.folderMapped ?? false;
    final pastas = pastasNaLista(Omnia.pastas);
    final String apoio;
    if (s == null) {
      apoio = 'Verificando...';
    } else if (configured) {
      apoio = todas
          ? 'Todas conectadas. Clique numa pasta para abrir no Explorador.'
          : 'O OMNIA liga todas as pastas do servidor, cada uma numa letra.';
    } else if (s.inNetwork) {
      apoio =
          'O master ainda não marcou qual computador compartilha as pastas.';
    } else {
      apoio =
          'Este computador não está numa rede OMNIA. Configure o servidor à mão.';
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(
          OmniaUi.s6, OmniaUi.s6 - 4, OmniaUi.s6, OmniaUi.s6),
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kOmniaLarguraConteudo),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Arquivos', style: OmniaUi.tituloPagina(p)),
                const SizedBox(height: OmniaUi.s5),
                if (Platform.isWindows)
                  _card(p, [
                    Text('Pastas da empresa', style: OmniaUi.titulo(p)),
                    const SizedBox(height: OmniaUi.s1),
                    Text(apoio, style: OmniaUi.apoio(p)),
                    if (pastas.isNotEmpty) ...[
                      const SizedBox(height: OmniaUi.s4),
                      Wrap(
                        spacing: OmniaUi.s3,
                        runSpacing: OmniaUi.s3,
                        children: [
                          for (final x in pastas)
                            OmniaUnidade(
                                pasta: x,
                                onAbrir: (y) {
                                  final l = y.letra;
                                  if (l != null) Omnia.abrirLetra(l);
                                }),
                        ],
                      ),
                    ],
                    if (s != null && (!todas || !configured)) ...[
                      const SizedBox(height: OmniaUi.s3),
                      if (configured)
                        ElevatedButton.icon(
                          onPressed: _busy ? null : _conectar,
                          icon: _busy
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: p.muted))
                              : const Icon(Icons.link, size: 18),
                          label:
                              Text(_busy ? 'Conectando...' : 'Conectar pastas'),
                        )
                      else if (!s.inNetwork)
                        ElevatedButton.icon(
                          onPressed: _settings,
                          icon: const Icon(Icons.settings_outlined, size: 18),
                          label: const Text('Configurar'),
                        ),
                    ],
                    if (_message.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: OmniaUi.s2),
                        child: Text(_message,
                            style: OmniaUi.apoio(p).copyWith(color: p.off)),
                      ),
                  ]),
                if (Platform.isWindows) ...[
                  Divider(height: 1, color: p.line),
                  const SizedBox(height: OmniaUi.s5),
                ],
                _card(p, [
                  Text('Transferir arquivos com o servidor',
                      style: OmniaUi.titulo(p)),
                  const SizedBox(height: OmniaUi.s1),
                  Text(
                      'Abre as pastas do servidor numa janela para enviar e baixar.',
                      style: OmniaUi.apoio(p)),
                  const SizedBox(height: OmniaUi.s3),
                  OutlinedButton.icon(
                    onPressed: Omnia.serverId.isEmpty
                        ? null
                        : () => connect(context, Omnia.serverId,
                            isFileTransfer: true),
                    icon: const Icon(Icons.drive_folder_upload_outlined,
                        size: 18),
                    label: const Text('Abrir a transferência'),
                  ),
                ]),
              ],
            ),
          ),
        )
      ],
    );
  }
}
