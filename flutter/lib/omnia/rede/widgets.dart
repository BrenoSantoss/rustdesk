// OMNIA: telas da rede intranet (aviso do convite, cartão da rede,
// formulário do convite e selo "Na rede"). Sem `bind`: quem liga ao app é
// rede_app.dart e dialogos.dart.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';

BoxDecoration _cartao(OmniaPalette p, {Color? borda}) => BoxDecoration(
      color: p.panel,
      borderRadius: BorderRadius.circular(OmniaUi.raio),
      border:
          Border.all(color: borda ?? p.line, width: borda == null ? 1 : 1.5),
    );

TextStyle _titulo(OmniaPalette p) =>
    TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.text);

/// Aviso no topo do Início quando chega convite para este computador.
class ConviteBanner extends StatelessWidget {
  const ConviteBanner({
    super.key,
    required this.convites,
    required this.onResponder,
    this.ocupado = false,
  });

  final List<Convite> convites;
  final void Function(Convite c, bool aceitar) onResponder;
  final bool ocupado;

  static String texto(Convite c) => c.usuario == null
      ? '${c.convidadoPor} convidou este computador para a rede ${c.redeNome}.'
      : '${c.convidadoPor} convidou este computador para a rede ${c.redeNome}, '
          'entrando como ${c.usuario}.';

  @override
  Widget build(BuildContext context) {
    if (convites.isEmpty) return const SizedBox.shrink();
    final p = OmniaPalette.of(context);
    return Column(
      children: [
        for (final c in convites)
          Container(
            margin: const EdgeInsets.only(bottom: OmniaUi.s5),
            padding: const EdgeInsets.all(OmniaUi.s4),
            decoration: _cartao(p, borda: p.primary),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Convite para a rede ${c.redeNome}', style: _titulo(p)),
                const SizedBox(height: 6),
                Text(texto(c), style: TextStyle(color: p.text, height: 1.4)),
                if (c.compartilhaPastas)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                        'Este computador vai compartilhar as pastas da rede.',
                        style: TextStyle(fontSize: 12.5, color: p.muted)),
                  ),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  ElevatedButton(
                    onPressed: ocupado ? null : () => onResponder(c, true),
                    child: const Text('Aceitar'),
                  ),
                  OutlinedButton(
                    onPressed: ocupado ? null : () => onResponder(c, false),
                    child: const Text('Recusar'),
                  ),
                ]),
              ],
            ),
          ),
      ],
    );
  }
}

/// Cartão "Rede intranet" do Início. Um callback null esconde o botão dele.
class RedeCard extends StatelessWidget {
  const RedeCard({
    super.key,
    required this.fase,
    this.estado,
    required this.masterLogado,
    this.onCriarRede,
    this.onEntrarMaster,
    this.onPessoas,
    this.onSairMaster,
  });

  final FaseRede fase;
  final EstadoAparelho? estado;
  final bool masterLogado;
  final VoidCallback? onCriarRede;
  final VoidCallback? onEntrarMaster;
  final VoidCallback? onPessoas;
  final VoidCallback? onSairMaster;

  @override
  Widget build(BuildContext context) {
    if (fase == FaseRede.naoConfigurado) return const SizedBox.shrink();
    final p = OmniaPalette.of(context);
    final e = estado;
    String titulo = 'Rede intranet';
    String? linha;
    Color? corLinha;
    final botoes = <Widget>[];

    switch (fase) {
      case FaseRede.naoConfigurado:
        break;
      case FaseRede.carregando:
        linha = 'Verificando a rede...';
        break;
      case FaseRede.semContato:
        linha = 'Sem contato com o cadastro da rede';
        corLinha = p.warn;
        break;
      case FaseRede.jaRegistrado:
        linha = 'Este computador já está registrado com outra chave. '
            'Peça ao master para liberar.';
        corLinha = p.off;
        break;
      case FaseRede.semRede:
        linha =
            'Para entrar numa rede que já existe, peça um convite ao master';
        if (onCriarRede != null) {
          botoes.add(ElevatedButton.icon(
            onPressed: onCriarRede,
            icon: const Icon(Icons.hub_outlined, size: 18),
            label: const Text('Criar rede intranet'),
          ));
        }
        break;
      case FaseRede.naRede:
        titulo = 'Rede ${e?.redeNome ?? ''}';
        linha = e?.usuario != null
            ? 'Você entrou como ${e!.usuario}'
            : 'Computador sem pessoa';
        corLinha = p.ok;
        if (e?.souMaster == true) {
          if (masterLogado) {
            if (onPessoas != null) {
              // Contornado: o botão cheio da tela é o das pastas.
              botoes.add(OutlinedButton.icon(
                onPressed: onPessoas,
                icon: const Icon(Icons.people_alt_outlined, size: 18),
                label: const Text('Pessoas e computadores'),
              ));
            }
            if (onSairMaster != null) {
              botoes.add(TextButton(
                onPressed: onSairMaster,
                child: const Text('Sair do modo master'),
              ));
            }
          } else if (onEntrarMaster != null) {
            botoes.add(OutlinedButton.icon(
              onPressed: onEntrarMaster,
              icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
              label: const Text('Entrar como master'),
            ));
          }
        }
        break;
    }

    // Faixa discreta no pé do Início (sem caixa): a rede é contexto, não a
    // tarefa principal da tela.
    final info = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.primarySoft,
            borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
          ),
          child: Icon(Icons.hub_outlined, size: 20, color: p.primaryText),
        ),
        const SizedBox(width: OmniaUi.s3),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(titulo, style: _titulo(p)),
              if (linha != null)
                Text(linha,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: corLinha ?? p.muted)),
              if (fase == FaseRede.semContato)
                Text('O acesso remoto e as pastas continuam funcionando.',
                    style: TextStyle(fontSize: 12.5, color: p.muted)),
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(builder: (context, c) {
      // Abaixo disso o nome da rede quebrava em duas linhas ao lado dos
      // botões (visto na prévia de 700 px): os botões vão para baixo.
      final largo = c.maxWidth >= 680;
      if (botoes.isEmpty) return info;
      if (!largo) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            info,
            const SizedBox(height: OmniaUi.s3),
            Wrap(spacing: 8, runSpacing: 8, children: botoes),
          ],
        );
      }
      return Row(children: [
        Expanded(child: info),
        const SizedBox(width: OmniaUi.s4),
        Wrap(spacing: 8, runSpacing: 8, children: botoes),
      ]);
    });
  }
}

/// Conteúdo da janela "Convidar <computador> para a rede".
class ConvidarFormulario extends StatefulWidget {
  const ConvidarFormulario({
    super.key,
    required this.nomeComputador,
    required this.rustdeskId,
    required this.membros,
    this.servidorAtual,
    required this.onEnviar,
    required this.onCancelar,
    this.ocupado = false,
    this.erro,
  });

  final String nomeComputador;
  final String rustdeskId;
  final List<Membro> membros;

  /// Quem já compartilha as pastas; com ele, a marca fica travada.
  final DispositivoRede? servidorAtual;
  final void Function(String? membroId, bool compartilhaPastas) onEnviar;
  final VoidCallback onCancelar;
  final bool ocupado;
  final String? erro;

  @override
  State<ConvidarFormulario> createState() => _ConvidarFormularioState();
}

class _ConvidarFormularioState extends State<ConvidarFormulario> {
  String? _membroId;
  bool _pastas = false;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final ativos = widget.membros.where((m) => m.ativo).toList();
    final travado = widget.servidorAtual != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${widget.nomeComputador} (${widget.rustdeskId})',
            style: TextStyle(color: p.muted)),
        const SizedBox(height: 12),
        Text('Entra como', style: TextStyle(fontSize: 12.5, color: p.muted)),
        EscolhaDeUsuario(
          membros: ativos,
          valor: _membroId,
          habilitado: !widget.ocupado,
          onMudar: (v) => setState(() => _membroId = v),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _pastas,
          onChanged: travado || widget.ocupado
              ? null
              : (v) => setState(() => _pastas = v ?? false),
          title: const Text('Compartilha as pastas da rede'),
        ),
        if (travado)
          Text(
              'Hoje quem compartilha é ${widget.servidorAtual!.nomeMostrado}. '
              'Tire a marca dele antes.',
              style: TextStyle(fontSize: 12.5, color: p.muted)),
        if (widget.erro != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(widget.erro!,
                style: TextStyle(fontSize: 12.5, color: p.off)),
          ),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton(
            onPressed: widget.ocupado ? null : widget.onCancelar,
            child: const Text('Cancelar'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: widget.ocupado
                ? null
                : () => widget.onEnviar(_membroId, travado ? false : _pastas),
            child: const Text('Enviar convite'),
          ),
        ]),
      ],
    );
  }
}

/// Lista sempre aberta para escolher com qual usuário um computador entra:
/// "Sem pessoa" e os membros ativos. Um clique escolhe.
class EscolhaDeUsuario extends StatelessWidget {
  const EscolhaDeUsuario({
    super.key,
    required this.membros,
    required this.valor,
    required this.onMudar,
    this.habilitado = true,
  });

  final List<Membro> membros;
  final String? valor;
  final ValueChanged<String?> onMudar;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final ativos = membros.where((m) => m.ativo).toList();
    Widget opcao(String? id, String texto) => RadioListTile<String?>(
          dense: true,
          contentPadding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          value: id,
          groupValue: valor,
          onChanged: habilitado ? onMudar : null,
          title: Text(texto, style: TextStyle(color: p.text)),
        );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 240),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            opcao(null, 'Sem pessoa'),
            for (final m in ativos) opcao(m.id, '${m.nome} (${m.usuario})'),
          ],
        ),
      ),
    );
  }
}

/// Pastas compartilhadas pelo servidor da rede. Um clique abre a pasta.
class PastasServidorLista extends StatelessWidget {
  const PastasServidorLista({
    super.key,
    required this.pastas,
    required this.onAbrir,
    this.carregando = false,
    this.erro,
    this.titulo,
  });

  final PastasDaRede? pastas;
  final void Function(String pasta) onAbrir;
  final bool carregando;
  final String? erro;

  /// Título no lugar de "Pastas compartilhadas por <servidor>".
  final String? titulo;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final s = pastas;
    Widget recado(String t, {Color? cor}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(t, style: TextStyle(color: cor ?? p.muted, height: 1.4)),
        );
    final filhos = <Widget>[];
    if (carregando) {
      filhos.add(recado('Buscando as pastas...'));
    } else if (erro != null) {
      filhos.add(recado(erro!, cor: p.off));
    } else if (s == null) {
      filhos.add(recado('Nenhum computador da rede compartilha pastas. '
          'O master marca um em Pessoas e computadores.'));
    } else {
      filhos.add(Text(titulo ?? 'Pastas compartilhadas por ${s.servidorNome}',
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w600, color: p.text)));
      if (s.pastas.isEmpty) {
        filhos.add(recado('${s.servidorNome} ainda não publicou as pastas. '
            'Abra o OMNIA nele e espere uns minutos.'));
      }
      for (final pasta in s.pastas) {
        filhos.add(ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.folder_shared_outlined, color: p.primary),
          title: Text(pasta, style: TextStyle(color: p.text)),
          trailing: Icon(Icons.open_in_new, size: 18, color: p.muted),
          onTap: () => onAbrir(pasta),
        ));
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: filhos,
    );
  }
}

/// Níveis de quem entra na rede, na ordem em que aparecem.
const Map<String, String> kOmniaNiveis = {
  'master': 'Master',
  'tecnico': 'Técnico',
  'usuario': 'Usuário',
};

/// Escolha do nível (Master, Técnico, Usuário) em três botões dentro da
/// própria janela. Sem lista suspensa: ela abria por baixo das janelas do
/// OMNIA, travava os campos e ficava presa na tela depois de fechar.
class EscolhaDeNivel extends StatelessWidget {
  const EscolhaDeNivel({
    super.key,
    required this.valor,
    required this.onMudar,
    this.habilitado = true,
  });

  final String valor;
  final ValueChanged<String> onMudar;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Nível', style: OmniaUi.apoio(p)),
        const SizedBox(height: OmniaUi.s1),
        Row(children: [
          for (final e in kOmniaNiveis.entries) ...[
            if (e.key != kOmniaNiveis.keys.first)
              const SizedBox(width: OmniaUi.s2),
            Expanded(child: _opcao(p, e.key, e.value)),
          ],
        ]),
      ],
    );
  }

  Widget _opcao(OmniaPalette p, String chave, String rotulo) {
    final sel = chave == valor;
    return Semantics(
      button: true,
      selected: sel,
      enabled: habilitado,
      label: 'Nível $rotulo',
      excludeSemantics: true,
      onTap: habilitado ? () => onMudar(chave) : null,
      child: Material(
        color: sel ? p.primarySoft : p.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
          side: BorderSide(
              color: sel ? p.primaryText : p.line, width: sel ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
          onTap: habilitado ? () => onMudar(chave) : null,
          child: Container(
            height: OmniaUi.alvoMinimo,
            alignment: Alignment.center,
            child: Text(
              rotulo,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                color: !habilitado ? p.muted : (sel ? p.primaryText : p.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selo pequeno para computador que já está na rede.
class SeloNaRede extends StatelessWidget {
  const SeloNaRede({super.key});

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: p.okSoft,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text('Na rede',
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: p.ok)),
    );
  }
}
