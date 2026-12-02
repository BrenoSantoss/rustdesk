// OMNIA: página Início do Windows: avisos, convite da rede, a situação da
// empresa em destaque, "Acessar outro computador" e, no pé, a rede.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/desktop/quick_connect.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/rede/widgets.dart';
import 'package:flutter_hbb/omnia/server_card.dart';
import 'package:flutter_hbb/omnia/widgets/inicio_layout.dart';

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
      builder: (context, _) => OmniaInicioLayout(
        avisos: [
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
        ],
        situacao: const OmniaServerCard(),
        acessar: const OmniaQuickConnect(),
        rede: rede.fase == FaseRede.naoConfigurado
            ? null
            : RedeCard(
                fase: rede.fase,
                estado: rede.estado,
                masterLogado: rede.masterLogado,
                onCriarRede: abrirCriarRede,
                onEntrarMaster: abrirEntrarMaster,
                onPessoas: widget.onPessoas,
                onSairMaster: rede.sairMaster,
              ),
      ),
    );
  }
}
