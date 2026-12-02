// OMNIA: "Acessar outro computador" do Início: campo do ID, botão e os
// últimos computadores acessados, em linhas. Sem ponte (quem liga ao app é
// quick_connect.dart), para testar e gerar a prévia.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/omnia/palette.dart';

/// ID em grupos de três, como o OMNIA mostra: 528128463 -> 528 128 463.
String idAgrupado(String id) {
  final s = id.replaceAll(' ', '');
  if (!RegExp(r'^\d{7,}$').hasMatch(s)) return s;
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

class ComputadorRecente {
  const ComputadorRecente({
    required this.nome,
    required this.id,
    required this.online,
    this.selo,
  });

  final String nome;
  final String id;
  final bool online;

  /// Convidar para a rede, "Na rede" ou "Convite enviado" (só o master).
  final Widget? selo;
}

class OmniaAcessarOutro extends StatelessWidget {
  const OmniaAcessarOutro({
    super.key,
    required this.controller,
    required this.onConectar,
    required this.recentes,
    required this.onAbrir,
  });

  final TextEditingController controller;
  final VoidCallback onConectar;
  final List<ComputadorRecente> recentes;
  final void Function(ComputadorRecente c) onAbrir;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Acessar outro computador', style: OmniaUi.titulo(p)),
        const SizedBox(height: OmniaUi.s3),
        Row(children: [
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: (_) => onConectar(),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z \-_.@]'))
              ],
              style: const TextStyle(
                  fontSize: 15, fontFeatures: [FontFeature.tabularFigures()]),
              decoration: const InputDecoration(
                hintText: 'ID do computador, ex.: 528 128 463',
                prefixIcon: Icon(Icons.computer_outlined, size: 20),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              ),
            ),
          ),
          const SizedBox(width: OmniaUi.s2),
          SizedBox(
            height: OmniaUi.alvoMinimo,
            child: ElevatedButton(
              onPressed: onConectar,
              child: const Text('Conectar'),
            ),
          ),
        ]),
        if (recentes.isNotEmpty) ...[
          const SizedBox(height: OmniaUi.s4),
          Text('Recentes', style: OmniaUi.apoio(p)),
          const SizedBox(height: OmniaUi.s1),
          for (var i = 0; i < recentes.length; i++) ...[
            if (i > 0) Divider(height: 1, color: p.line),
            _linha(p, recentes[i]),
          ],
        ],
      ],
    );
  }

  Widget _linha(OmniaPalette p, ComputadorRecente c) {
    return Semantics(
      button: true,
      label:
          'Acessar ${c.nome}, ID ${c.id}, ${c.online ? 'ligado' : 'desligado'}',
      child: InkWell(
        borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
        onTap: () => onAbrir(c),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: OmniaUi.alvoMinimo + 4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: OmniaUi.s1),
            child: Row(children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                    color: c.online ? p.ok : p.idle, shape: BoxShape.circle),
              ),
              const SizedBox(width: OmniaUi.s3),
              Expanded(
                child: Text(c.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        OmniaUi.corpo(p).copyWith(fontWeight: FontWeight.w500)),
              ),
              Text(idAgrupado(c.id),
                  style: OmniaUi.apoio(p).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()])),
              if (c.selo != null) ...[
                const SizedBox(width: OmniaUi.s2),
                c.selo!,
              ],
              const SizedBox(width: OmniaUi.s1),
              Icon(Icons.chevron_right, size: 18, color: p.muted),
            ]),
          ),
        ),
      ),
    );
  }
}
