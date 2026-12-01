// OMNIA: "Acessar outro computador" no Início do Windows: campo de ID,
// botão Conectar e até 3 computadores recentes.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_hbb/omnia/rede/widgets.dart';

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
            style: TextStyle(
                fontSize: 11, color: OmniaPalette.of(context).muted));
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
    final p = OmniaPalette.of(context);
    final recent = gFFI.recentPeersModel.peers.take(3).toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Acessar outro computador',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: p.text)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _id,
                onSubmitted: (_) => _go(),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z \-_.@]'))
                ],
                style: const TextStyle(
                    fontSize: 15, fontFeatures: [FontFeature.tabularFigures()]),
                decoration: const InputDecoration(
                  hintText: 'Digite o ID do computador',
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 40,
              child: ElevatedButton(
                onPressed: _go,
                child: const Text('Conectar'),
              ),
            ),
          ]),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: i < recent.length
                      ? _PeerTile(
                          name: _name(recent[i]),
                          id: recent[i].id,
                          online: recent[i].online,
                          onTap: () => connect(context, recent[i].id),
                          trailing: _rede(recent[i]),
                        )
                      : const SizedBox(),
                ),
              ],
            ]),
          ],
        ],
      ),
    );
  }
}

class _PeerTile extends StatelessWidget {
  const _PeerTile({
    required this.name,
    required this.id,
    required this.online,
    required this.onTap,
    this.trailing,
  });

  final String name;
  final String id;
  final bool online;
  final VoidCallback onTap;

  /// Convidar para a rede, ou o selo "Na rede".
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    return Material(
      color: p.panel2,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                      color: online ? p.ok : p.idle, shape: BoxShape.circle),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: p.text)),
                ),
                if (trailing != null) trailing!,
              ]),
              const SizedBox(height: 2),
              Text(id,
                  style: TextStyle(
                      fontSize: 12,
                      color: p.muted,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          ),
        ),
      ),
    );
  }
}
