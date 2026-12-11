// OMNIA: situação da empresa no Início (Windows e Android). No Windows é o
// topo da tela, sem caixa: o anel do logo como indicador, a situação em letra
// grande e as pastas como unidades. No celular, a mesma coisa num cartão.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/erros.dart';
import 'package:flutter_hbb/omnia/intranet.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/widgets/pastas_lista.dart';
import 'package:flutter_hbb/omnia/widgets/status_hero.dart';

List<PastaNaLista> pastasNaLista(List<SituacaoPasta> s) =>
    [for (final x in s) PastaNaLista(x.pasta, x.letra, x.ligada, x.erro)];

/// Situação mostrada no próprio servidor das pastas.
IntranetView visaoDoServidor(List<String> pastas) => IntranetView(
      headline: 'Este computador é o servidor das pastas',
      tone: DotState.ok,
      checks: [
        const IntranetCheck(DotState.ok, 'Servidor ligado'),
        const IntranetCheck(DotState.ok, 'Na rede da empresa'),
        pastas.isEmpty
            ? const IntranetCheck(
                DotState.warn, 'Nenhuma pasta compartilhada neste Windows')
            : IntranetCheck(DotState.ok, 'Compartilhando ${pastas.join(', ')}'),
      ],
      primaryAction: IntranetAction.none,
    );

class OmniaServerCard extends StatefulWidget {
  const OmniaServerCard({super.key, this.compact = false});

  /// Versão em cartão, para o celular.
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
      msg = await Omnia.connectFolders(context, abrirDepois: true);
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

  /// No celular: confere se o servidor está ligado antes de abrir a
  /// transferência de arquivos, para não cair num erro do servidor público.
  Future<void> _arquivosDoServidor() async {
    if (_busy) return;
    final id = Omnia.serverId;
    setState(() {
      _busy = true;
      _message = '';
      _erro = false;
    });
    final online = await Omnia.servidorOnline(id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (online == false) {
        _message = kErroServidorDesligado;
        _erro = true;
      }
    });
    if (online == false) {
      _refresh();
      return;
    }
    connect(context, id, isFileTransfer: true);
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

  Widget _moldura(OmniaPalette p, Widget filho) => widget.compact
      ? Container(
          padding: const EdgeInsets.all(OmniaUi.s4),
          decoration: OmniaUi.cartao(p),
          child: filho,
        )
      : filho;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    if (isWindows && Omnia.souOServidor) {
      return _moldura(
        p,
        OmniaStatusHero(
          view: visaoDoServidor(OmniaRedeApp.rede.minhasPastas),
          compact: widget.compact,
          extras: [
            OutlinedButton.icon(
              onPressed: abrirPastasDoServidor,
              icon: const Icon(Icons.folder_shared_outlined, size: 18),
              label: const Text('Abrir as pastas'),
            ),
          ],
        ),
      );
    }
    return _moldura(
      p,
      OmniaStatusHero(
        view: _view,
        compact: widget.compact,
        pastas: isWindows ? pastasNaLista(Omnia.pastas) : const [],
        ocupado: _busy,
        mensagem: _message,
        erro: _erro,
        onConectar: _conectar,
        onDesconectar: _desconectar,
        // Numa rede tudo é automático: a engrenagem só aparece para quem
        // configura à mão.
        onConfigurar: Omnia.naRede ? null : _settings,
        onAbrir: _abrir,
        extras: [
          // No celular não há unidade de rede: transferência de arquivos.
          if (!isWindows && Omnia.serverId.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _busy ? null : _arquivosDoServidor,
              icon: const Icon(Icons.folder_shared_outlined, size: 18),
              label: const Text('Arquivos do servidor'),
            ),
        ],
      ),
    );
  }
}
