// OMNIA: a ordem e o respiro do Início do Windows. Avisos no alto, a
// situação da empresa em destaque, depois "Acessar outro computador" e, no
// pé, a rede. Seções separadas por espaço e uma linha fina, sem caixas
// iguais empilhadas. Conteúdo alinhado à esquerda, até 760 px de largura.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/palette.dart';

const double kOmniaLarguraConteudo = 760;

class OmniaInicioLayout extends StatelessWidget {
  const OmniaInicioLayout({
    super.key,
    this.avisos = const [],
    required this.situacao,
    required this.acessar,
    this.rede,
  });

  /// Avisos do sistema e convites (cada um já com o próprio espaço embaixo).
  final List<Widget> avisos;
  final Widget situacao;
  final Widget acessar;
  final Widget? rede;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final divisoria = Divider(height: 1, thickness: 1, color: p.line);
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
                ...avisos,
                situacao,
                const SizedBox(height: OmniaUi.s6),
                divisoria,
                const SizedBox(height: OmniaUi.s5),
                acessar,
                if (rede != null) ...[
                  const SizedBox(height: OmniaUi.s6),
                  divisoria,
                  const SizedBox(height: OmniaUi.s5),
                  rede!,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
