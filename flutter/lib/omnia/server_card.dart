// OMNIA: cartão "Servidor da empresa", em destaque no Início (Windows e
// Android). Anel com os três testes, as pastas da rede (todas, ligadas
// sozinhas) e um botão só por situação.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/intranet.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/widgets/pastas_lista.dart';
import 'package:flutter_hbb/omnia/widgets/status_ring.dart';

List<PastaNaLista> pastasNaLista(List<SituacaoPasta> s) =>
    [for (final x in s) PastaNaLista(x.pasta, x.letra, x.ligada, x.erro)];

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
  bool _erro = false;
  bool _busy = false;
  Timer? _timer;

  void _mudouRede() {
    if (!mounted) return;
    setState(() {});
    _tentarAuto();
  }

  void _tentarAuto() {
    Omnia.maybeAutoConnect(context, (msg) {
      if (mounted) {
        setState(() {
          _message = msg;
          _erro = msg.isNotEmpty;
        });
      }
      _refresh();
    });
  }

  @override
  void initState() {
    super.initState();
    OmniaRedeApp.rede.addListener(_mudouRede);
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh());
    _tentarAuto();
  }

  @override
  void dispose() {
    OmniaRedeApp.rede.removeListener(_mudouRede);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final s = await Omnia.snapshot();
    if (mounted) setState(() => _view = describeIntranet(s));
  }

  Future<void> _conectar() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
    });
    String msg;
    try {
      msg = await Omnia.connectFolders(context);
    } catch (e) {
      msg = 'Não deu certo: $e';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = msg;
      _erro = msg.isNotEmpty;
    });
    _refresh();
  }

  Future<void> _desconectar() async {
    final msg = await Omnia.disconnectFolders();
    if (!mounted) return;
    setState(() {
      _message = msg;
      _erro = false;
    });
    _refresh();
  }

  Future<void> _settings() async {
    await Omnia.showSettings();
    _refresh();
  }

  Future<void> _abrir(PastaNaLista p) async {
    final letra = p.letra;
    if (letra != null) await Omnia.abrirLetra(letra);
  }

  /// No próprio servidor das pastas: ele não liga pasta em si mesmo.
  Widget _cartaoDoServidor(OmniaPalette p) {
    final pastas = OmniaRedeApp.rede.minhasPastas;
    return Container(
      padding: EdgeInsets.all(widget.compact ? OmniaUi.s3 : OmniaUi.s4),
      decoration: OmniaUi.cartao(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Servidor da empresa', style: OmniaUi.titulo(p)),
          const SizedBox(height: OmniaUi.s1),
          Row(children: [
            Icon(Icons.check_circle, size: 16, color: p.ok),
            const SizedBox(width: OmniaUi.s2),
            Expanded(
              child: Text('Este computador compartilha as pastas da rede',
                  style: OmniaUi.corpo(p)
                      .copyWith(fontWeight: FontWeight.w500, color: p.ok)),
            ),
          ]),
          const SizedBox(height: OmniaUi.s3),
          if (pastas.isEmpty)
            Text('Nenhuma pasta compartilhada neste Windows.',
                style: OmniaUi.apoio(p))
          else
            Wrap(
              spacing: OmniaUi.s2,
              runSpacing: OmniaUi.s2,
              children: [
                for (final nome in pastas)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: OmniaUi.s3, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.panel2,
                      borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
                    ),
                    child: Text(nome, style: OmniaUi.corpo(p)),
                  ),
              ],
            ),
          const SizedBox(height: OmniaUi.s3),
          OutlinedButton.icon(
            onPressed: abrirPastasDoServidor,
            icon: const Icon(Icons.folder_shared_outlined, size: 18),
            label: const Text('Abrir as pastas'),
          ),
        ],
      ),
    );
  }

  Widget _botaoPrincipal(IntranetView v) {
    final p = OmniaPalette.of(context);
    switch (v.primaryAction) {
      case IntranetAction.configure:
        return ElevatedButton.icon(
          onPressed: _busy ? null : _settings,
          icon: const Icon(Icons.settings_outlined, size: 18),
          label: const Text('Configurar'),
        );
      case IntranetAction.connectFolder:
        return ElevatedButton.icon(
          onPressed: _busy ? null : _conectar,
          icon: _busy
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: p.muted))
              : const Icon(Icons.link, size: 18),
          label: Text(_busy ? 'Conectando...' : 'Conectar pastas'),
        );
      case IntranetAction.openFolder:
        return TextButton.icon(
          onPressed: _busy ? null : _desconectar,
          icon: const Icon(Icons.link_off, size: 18),
          label: const Text('Desconectar'),
        );
      case IntranetAction.none:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    if (isWindows && Omnia.souOServidor) return _cartaoDoServidor(p);
    final v = _view;
    final compact = widget.compact;
    final pastas = isWindows ? pastasNaLista(Omnia.pastas) : <PastaNaLista>[];
    return Container(
      padding: EdgeInsets.all(compact ? OmniaUi.s3 : OmniaUi.s4),
      decoration: OmniaUi.cartao(p),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusRing(
            dots: v?.dots ?? const [DotState.idle, DotState.idle, DotState.idle],
            size: compact ? 56 : 72,
          ),
          SizedBox(width: compact ? OmniaUi.s3 : OmniaUi.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text('Servidor da empresa', style: OmniaUi.titulo(p)),
                  ),
                  // Numa rede tudo é automático: a engrenagem só aparece
                  // para quem configura à mão.
                  if (!Omnia.naRede)
                    IconButton(
                      tooltip: 'Configurar o servidor das pastas',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.settings_outlined,
                          size: 20, color: p.muted),
                      onPressed: _busy ? null : _settings,
                    ),
                ]),
                Text(
                  v?.headline ?? 'Verificando a rede...',
                  style: OmniaUi.corpo(p).copyWith(
                      fontWeight: FontWeight.w500,
                      color: v == null ? p.muted : dotColor(v.tone, p)),
                ),
                if (v != null) ...[
                  const SizedBox(height: OmniaUi.s2),
                  Wrap(
                    spacing: OmniaUi.s4,
                    runSpacing: OmniaUi.s1,
                    children: [
                      for (final c in v.checks)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: dotColor(c.state, p),
                                shape: BoxShape.circle),
                          ),
                          const SizedBox(width: OmniaUi.s2),
                          Text(c.label, style: OmniaUi.apoio(p)),
                        ]),
                    ],
                  ),
                  if (pastas.isNotEmpty) ...[
                    const SizedBox(height: OmniaUi.s3),
                    OmniaPastasLista(pastas: pastas, onAbrir: _abrir),
                  ],
                  const SizedBox(height: OmniaUi.s3),
                  Wrap(spacing: OmniaUi.s2, runSpacing: OmniaUi.s2, children: [
                    _botaoPrincipal(v),
                    // No celular não há unidade de rede: transferência.
                    if (!isWindows && Omnia.serverId.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => connect(context, Omnia.serverId,
                            isFileTransfer: true),
                        icon: const Icon(Icons.folder_shared_outlined, size: 18),
                        label: const Text('Arquivos do servidor'),
                      ),
                  ]),
                ],
                if (_message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: OmniaUi.s2),
                    child: Text(_message,
                        style: OmniaUi.apoio(p)
                            .copyWith(color: _erro ? p.off : p.muted)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
