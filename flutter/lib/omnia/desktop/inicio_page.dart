// OMNIA: página Início do Windows (layout A): avisos, servidor em
// destaque e acesso a outro computador.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/desktop/quick_connect.dart';
import 'package:flutter_hbb/omnia/server_card.dart';

class OmniaInicioPage extends StatelessWidget {
  const OmniaInicioPage({super.key, required this.banner});

  /// Avisos do sistema (instalar, permissões, atualização).
  final Widget banner;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        banner,
        const OmniaServerCard(),
        const SizedBox(height: 14),
        const OmniaQuickConnect(),
      ],
    );
  }
}
