// OMNIA: o topo do Início. O anel do logo vira o indicador da empresa (cada
// ponto é um teste), a situação vem em letra grande e as pastas aparecem como
// unidades do Windows, com a letra em destaque. Sem ponte, para testar e
// para gerar a prévia em imagem.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/widgets/pastas_lista.dart';
import 'package:flutter_hbb/omnia/widgets/status_ring.dart';

class OmniaStatusHero extends StatelessWidget {
  const OmniaStatusHero({
    super.key,
    required this.view,
    this.pastas = const [],
    this.compact = false,
    this.ocupado = false,
    this.mensagem = '',
    this.erro = false,
    this.onConectar,
    this.onDesconectar,
    this.onConfigurar,
    this.onAbrir,
    this.extras = const [],
  });

  /// Null = ainda verificando.
  final IntranetView? view;
  final List<PastaNaLista> pastas;

  /// Celular: anel e título menores.
  final bool compact;
  final bool ocupado;
  final String mensagem;
  final bool erro;
  final VoidCallback? onConectar;
  final VoidCallback? onDesconectar;

  /// Null = sem a engrenagem (numa rede tudo é automático).
  final VoidCallback? onConfigurar;
  final void Function(PastaNaLista p)? onAbrir;

  /// Botões a mais (ex.: "Arquivos do servidor" no celular).
  final List<Widget> extras;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final v = view;
    final titulo = v?.headline ?? 'Verificando a empresa...';
    final principal = v == null ? null : _botao(p, v);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Semantics(
              label: 'Situação da empresa: $titulo',
              child: StatusRing(
                dots: v?.dots ??
                    const [DotState.idle, DotState.idle, DotState.idle],
                size: compact ? 64 : 120,
                fundo: compact ? p.panel : p.bg,
              ),
            ),
            SizedBox(width: compact ? OmniaUi.s3 : OmniaUi.s5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: compact ? 19 : 28,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      letterSpacing: compact ? 0 : -0.4,
                      color: v == null ? p.muted : p.text,
                    ),
                  ),
                  if (v != null) ...[
                    const SizedBox(height: OmniaUi.s2),
                    Wrap(
                      spacing: OmniaUi.s4,
                      runSpacing: OmniaUi.s1,
                      children: [for (final c in v.checks) _teste(p, c)],
                    ),
                  ],
                ],
              ),
            ),
            if (onConfigurar != null)
              IconButton(
                tooltip: 'Configurar o servidor das pastas',
                icon: Icon(Icons.settings_outlined, size: 20, color: p.muted),
                onPressed: ocupado ? null : onConfigurar,
              ),
          ],
        ),
        if (pastas.isNotEmpty) ...[
          SizedBox(height: compact ? OmniaUi.s3 : OmniaUi.s5),
          Wrap(
            spacing: OmniaUi.s3,
            runSpacing: OmniaUi.s3,
            children: [
              for (final x in pastas) OmniaUnidade(pasta: x, onAbrir: onAbrir),
            ],
          ),
        ],
        if (principal != null || extras.isNotEmpty) ...[
          SizedBox(height: compact ? OmniaUi.s3 : OmniaUi.s4),
          Wrap(
            spacing: OmniaUi.s2,
            runSpacing: OmniaUi.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [if (principal != null) principal, ...extras],
          ),
        ],
        if (mensagem.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: OmniaUi.s2),
            child: Text(mensagem,
                style:
                    OmniaUi.apoio(p).copyWith(color: erro ? p.off : p.muted)),
          ),
      ],
    );
  }

  Widget _teste(OmniaPalette p, IntranetCheck c) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
              color: dotColor(c.state, p), shape: BoxShape.circle),
        ),
        const SizedBox(width: OmniaUi.s2),
        // Em janela estreita o texto quebra em vez de vazar pelo lado.
        Flexible(child: Text(c.label, style: OmniaUi.apoio(p))),
      ]);

  Widget? _botao(OmniaPalette p, IntranetView v) {
    switch (v.primaryAction) {
      case IntranetAction.configure:
        return ElevatedButton.icon(
          onPressed: ocupado ? null : onConfigurar,
          icon: const Icon(Icons.settings_outlined, size: 18),
          label: const Text('Configurar'),
        );
      case IntranetAction.connectFolder:
        if (onConectar == null) return null;
        return ElevatedButton.icon(
          onPressed: ocupado ? null : onConectar,
          icon: ocupado
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: p.muted))
              : const Icon(Icons.link, size: 18),
          label: Text(ocupado ? 'Conectando...' : 'Conectar pastas'),
        );
      case IntranetAction.openFolder:
        if (onDesconectar == null) return null;
        return TextButton.icon(
          onPressed: ocupado ? null : onDesconectar,
          icon: const Icon(Icons.link_off, size: 18),
          label: const Text('Desconectar as pastas'),
        );
      case IntranetAction.none:
        return null;
    }
  }
}

/// Uma pasta da empresa como unidade do Windows: a letra em destaque, o
/// nome e a situação. Clicável quando conectada (abre no Explorador).
class OmniaUnidade extends StatelessWidget {
  const OmniaUnidade({super.key, required this.pasta, this.onAbrir});

  final PastaNaLista pasta;
  final void Function(PastaNaLista p)? onAbrir;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final ligada = pasta.ligada;
    final letra = pasta.letra?.replaceAll(':', '') ?? '–';
    final situacao = ligada
        ? 'Conectada'
        : (pasta.erro.isNotEmpty
            ? 'Não conectada, ${pasta.erro}'
            : 'Não conectada');
    final abrir = onAbrir;
    final corpo = Container(
      width: 176,
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.fromLTRB(
          OmniaUi.s3, OmniaUi.s3, OmniaUi.s3, OmniaUi.s3),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
        border: Border.all(color: ligada ? p.primarySoft : p.line, width: 1),
      ),
      child: Row(children: [
        Container(
          width: 36,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: ligada ? p.primarySoft : p.panel2,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(letra,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: ligada ? p.primaryText : p.muted)),
        ),
        const SizedBox(width: OmniaUi.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(pasta.pasta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      OmniaUi.corpo(p).copyWith(fontWeight: FontWeight.w500)),
              Text(situacao,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      TextStyle(fontSize: 12, color: ligada ? p.ok : p.muted)),
            ],
          ),
        ),
      ]),
    );
    if (abrir == null || !ligada) {
      return Semantics(label: '${pasta.pasta}, $situacao', child: corpo);
    }
    return Semantics(
      button: true,
      label: 'Abrir ${pasta.pasta} ($letra:) no Explorador',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
          onTap: () => abrir(pasta),
          child: corpo,
        ),
      ),
    );
  }
}
