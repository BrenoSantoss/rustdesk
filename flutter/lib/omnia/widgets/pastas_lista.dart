// OMNIA: lista das pastas da rede (cartão do servidor e página Arquivos).
// Cada linha: letra, nome, situação e "Abrir". Sem dependência da ponte,
// para testar.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/palette.dart';

/// O que a lista precisa saber de cada pasta.
class PastaNaLista {
  const PastaNaLista(this.pasta, this.letra, this.ligada, [this.erro = '']);

  final String pasta;
  final String? letra;
  final bool ligada;
  final String erro;
}

class OmniaPastasLista extends StatelessWidget {
  const OmniaPastasLista({super.key, required this.pastas, this.onAbrir});

  final List<PastaNaLista> pastas;

  /// Abrir no Explorador. Null = sem o botão (ex.: celular).
  final void Function(PastaNaLista p)? onAbrir;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.panel2,
        borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
      ),
      padding: const EdgeInsets.symmetric(vertical: OmniaUi.s1),
      child: Column(
        children: [for (final item in pastas) _linha(p, item)],
      ),
    );
  }

  Widget _linha(OmniaPalette p, PastaNaLista item) {
    final abrir = onAbrir;
    final situacao = item.ligada
        ? 'Conectada'
        : (item.erro.isNotEmpty ? 'Não conectada, ${item.erro}' : 'Não conectada');
    final conteudo = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: OmniaUi.alvoMinimo),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: OmniaUi.s3, vertical: OmniaUi.s1),
        child: Row(children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: item.ligada ? p.primarySoft : p.panel,
              borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
              border: Border.all(color: item.ligada ? p.primarySoft : p.line),
            ),
            child: Text(item.letra?.replaceAll(':', '') ?? '–',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: item.ligada ? p.primaryText : p.muted)),
          ),
          const SizedBox(width: OmniaUi.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.pasta,
                    overflow: TextOverflow.ellipsis,
                    style: OmniaUi.corpo(p).copyWith(fontWeight: FontWeight.w500)),
                Row(children: [
                  Icon(item.ligada ? Icons.check_circle : Icons.circle_outlined,
                      size: 13, color: item.ligada ? p.ok : p.idle),
                  const SizedBox(width: OmniaUi.s1),
                  Flexible(
                    child: Text(situacao,
                        overflow: TextOverflow.ellipsis,
                        style: OmniaUi.apoio(p)
                            .copyWith(color: item.ligada ? p.ok : p.muted)),
                  ),
                ]),
              ],
            ),
          ),
          if (abrir != null && item.ligada)
            Icon(Icons.open_in_new, size: 16, color: p.muted),
        ]),
      ),
    );
    if (abrir == null || !item.ligada) {
      return Semantics(label: '${item.pasta}, $situacao', child: conteudo);
    }
    return Semantics(
      button: true,
      label: 'Abrir ${item.pasta} (${item.letra}) no Explorador',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
        onTap: () => abrir(item),
        child: conteudo,
      ),
    );
  }
}
