// OMNIA: página Início do Windows (layout A): avisos, convite da rede,
// servidor em destaque, cartão da rede e acesso a outro computador.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/desktop/quick_connect.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/rede/widgets.dart';
import 'package:flutter_hbb/omnia/server_card.dart';

class OmniaInicioPage extends StatefulWidget {
  const OmniaInicioPage({super.key, required this.banner, this.onPessoas});

  /// Avisos do sistema (instalar, permissões, atualização).
  final Widget banner;

  /// Abre a página Pessoas e computadores (só para o master logado).
  final VoidCallback? onPessoas;

  @override
  State<OmniaInicioPage> createState() => _OmniaInicioPageState();
}

class _OmniaInicioPageState extends State<OmniaInicioPage> {
  @override
  void initState() {
    super.initState();
    OmniaRedeApp.iniciar();
  }

  @override
  Widget build(BuildContext context) {
    final rede = OmniaRedeApp.rede;
    return ListenableBuilder(
      listenable: rede,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(OmniaUi.s5),
        children: [
          widget.banner,
          ConviteBanner(
            convites: rede.estado?.convites ?? const [],
            ocupado: rede.ocupado,
            onResponder: (c, aceitar) async {
              final msg = await rede.responder(c, aceitar);
              showToast(msg ??
                  (aceitar
                      ? 'Este computador entrou na rede ${c.redeNome}'
                      : 'Convite recusado'));
            },
          ),
          const OmniaServerCard(),
          const SizedBox(height: OmniaUi.s4),
          RedeCard(
            fase: rede.fase,
            estado: rede.estado,
            masterLogado: rede.masterLogado,
            onCriarRede: abrirCriarRede,
            onEntrarMaster: abrirEntrarMaster,
            onPessoas: widget.onPessoas,
            onSairMaster: rede.sairMaster,
          ),
          const SizedBox(height: OmniaUi.s4),
          const OmniaQuickConnect(),
        ],
      ),
    );
  }
}
