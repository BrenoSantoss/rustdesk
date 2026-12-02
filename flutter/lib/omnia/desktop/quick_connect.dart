// OMNIA: "Acessar outro computador" no Início do Windows: campo de ID,
// botão Conectar e até 3 computadores recentes.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_hbb/omnia/rede/widgets.dart';
import 'package:flutter_hbb/omnia/widgets/acessar.dart';

class OmniaQuickConnect extends StatefulWidget {
  const OmniaQuickConnect({super.key});

  @override
  State<OmniaQuickConnect> createState() => _OmniaQuickConnectState();
}

class _OmniaQuickConnectState extends State<OmniaQuickConnect> {
  final _id = TextEditingController();

  @override
  void initState() {
    super.initState();
    gFFI.recentPeersModel.addListener(_changed);
    if (gFFI.recentPeersModel.peers.isEmpty) {
      bind.mainLoadRecentPeers();
    }
  }

  @override
  void dispose() {
    gFFI.recentPeersModel.removeListener(_changed);
    _id.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _go() {
    final id = _id.text.replaceAll(' ', '').trim();
    if (id.isEmpty) return;
    connect(context, id);
  }

  String _name(Peer peer) {
    if (peer.alias.isNotEmpty) return peer.alias;
    if (peer.hostname.isNotEmpty) return peer.hostname;
    return peer.id;
  }

  /// Convidar, "Na rede" ou "Convite enviado", só para o master logado.
  Widget? _rede(Peer peer) {
    final rede = OmniaRedeApp.rede;
    if (!rede.masterLogado) return null;
    switch (rede.situacao(peer.id)) {
      case SituacaoConvidar.podeConvidar:
        return IconButton(
          tooltip: 'Convidar para a rede',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.person_add_alt_1, size: 18),
          onPressed: () => abrirConvidar(peer.id, _name(peer)),
        );
      case SituacaoConvidar.naRede:
        return const SeloNaRede();
      case SituacaoConvidar.pendente:
        return Text('Convite enviado',
            style:
                TextStyle(fontSize: 12, color: OmniaPalette.of(context).muted));
      case SituacaoConvidar.souEu:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OmniaRedeApp.rede,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final recent = gFFI.recentPeersModel.peers.take(3).toList();
    return OmniaAcessarOutro(
      controller: _id,
      onConectar: _go,
      recentes: [
        for (final peer in recent)
          ComputadorRecente(
            nome: _name(peer),
            id: peer.id,
            online: peer.online,
            selo: _rede(peer),
          ),
      ],
      onAbrir: (c) => connect(context, c.id),
    );
  }
}
