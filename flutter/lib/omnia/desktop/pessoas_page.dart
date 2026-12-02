// OMNIA: página "Pessoas e computadores" do master (Windows). Usuários,
// computadores da rede (com o acesso master) e convites esperando resposta.
// Atualiza a cada 20 s.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart' show situacaoAcesso;
import 'package:flutter_hbb/omnia/rede/widgets.dart' show kOmniaNiveis;

OmniaRede get _rede => OmniaRedeApp.rede;

String _doisDigitos(int n) => n.toString().padLeft(2, '0');

String vistoEm(DateTime? d, {DateTime? agora}) {
  if (d == null) return 'Ainda não visto';
  final hoje = agora ?? DateTime.now();
  final hora = '${_doisDigitos(d.hour)}:${_doisDigitos(d.minute)}';
  if (d.year == hoje.year && d.month == hoje.month && d.day == hoje.day) {
    return 'Visto às $hora';
  }
  return 'Visto em ${_doisDigitos(d.day)}/${_doisDigitos(d.month)} às $hora';
}

Future<void> _feito(Future<String?> acao, String ok) async {
  final msg = await acao;
  showToast(msg ?? ok);
}

class OmniaPessoasPage extends StatefulWidget {
  const OmniaPessoasPage({super.key});

  @override
  State<OmniaPessoasPage> createState() => _OmniaPessoasPageState();
}

class _OmniaPessoasPageState extends State<OmniaPessoasPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _rede.atualizarPainel();
    _timer = Timer.periodic(
        const Duration(seconds: 20), (_) => _rede.atualizarPainel());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _secao(OmniaPalette p, String titulo, List<Widget> linhas,
      {Widget? acao, String? apoio}) {
    // Seção sem caixa: título, apoio e as linhas separadas por uma linha fina
    // (lista densa pede linhas, não cartões).
    return Padding(
      padding: const EdgeInsets.only(bottom: OmniaUi.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(titulo, style: OmniaUi.titulo(p))),
            if (acao != null) acao,
          ]),
          if (apoio != null)
            Padding(
              padding: const EdgeInsets.only(right: OmniaUi.s2),
              child: Text(apoio, style: OmniaUi.apoio(p)),
            ),
          const SizedBox(height: OmniaUi.s3),
          for (final l in linhas) ...[
            Divider(height: 1, color: p.line),
            l,
          ],
          Divider(height: 1, color: p.line),
        ],
      ),
    );
  }

  Widget _linha(OmniaPalette p, String titulo, String sub,
      {Widget? inicio,
      Widget? fim,
      String? sub2,
      Color? corSub2,
      List<PopupMenuEntry<VoidCallback>>? menu}) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: OmniaUi.alvoMinimo + 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: OmniaUi.s2),
        child: Row(children: [
          if (inicio != null) ...[inicio, const SizedBox(width: OmniaUi.s3)],
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo,
                  overflow: TextOverflow.ellipsis,
                  style:
                      OmniaUi.corpo(p).copyWith(fontWeight: FontWeight.w500)),
              if (sub.isNotEmpty) Text(sub, style: OmniaUi.apoio(p)),
              if (sub2 != null)
                Text(sub2,
                    style: OmniaUi.apoio(p).copyWith(
                        color: corSub2 ?? p.muted,
                        fontWeight: FontWeight.w500)),
            ]),
          ),
          if (fim != null) fim,
          if (menu != null && menu.isNotEmpty)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Mais opções',
              icon: Icon(Icons.more_vert, color: p.muted, size: 20),
              onSelected: (f) => f(),
              itemBuilder: (_) => menu,
            ),
        ]),
      ),
    );
  }

  PopupMenuItem<VoidCallback> _item(String texto, VoidCallback f,
          {IconData? icone}) =>
      PopupMenuItem<VoidCallback>(
          value: f,
          child: Row(children: [
            if (icone != null) ...[
              Icon(icone, size: 18),
              const SizedBox(width: OmniaUi.s3)
            ],
            Text(texto),
          ]));

  Widget _vazio(OmniaPalette p, String texto) => Padding(
        padding: const EdgeInsets.symmetric(vertical: OmniaUi.s3),
        child: Text(texto, style: OmniaUi.apoio(p)),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _rede,
      builder: (context, _) {
        final p = OmniaPalette.of(context);
        final painel = _rede.painel;
        if (!_rede.masterLogado) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Entre como master para ver as pessoas e os computadores.',
                  style: OmniaUi.apoio(p)),
              const SizedBox(height: OmniaUi.s3),
              ElevatedButton(
                  onPressed: abrirEntrarMaster,
                  child: const Text('Entrar como master')),
            ]),
          );
        }
        if (painel == null) {
          return Center(
            child: _rede.aviso != null
                ? Text(_rede.aviso!, style: OmniaUi.apoio(p))
                : SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: p.primary)),
          );
        }
        final pendentes = painel.convites.where((c) => c.pendente).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(
              OmniaUi.s6, OmniaUi.s6 - 4, OmniaUi.s6, OmniaUi.s6),
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Pessoas e computadores',
                        style: OmniaUi.tituloPagina(p)),
                    Text('Rede ${painel.redeNome}', style: OmniaUi.apoio(p)),
                    const SizedBox(height: OmniaUi.s5),
                    if (_rede.aviso != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: OmniaUi.s3),
                        child: Text(_rede.aviso!,
                            style: OmniaUi.apoio(p).copyWith(color: p.warn)),
                      ),
                    _secao(
                      p,
                      'Computadores',
                      [
                        if (painel.dispositivos.isEmpty)
                          _vazio(p,
                              'Nenhum computador ainda. Convide pela lista "Acessar outro computador" no Início.'),
                        for (final d in painel.dispositivos) _dispositivo(p, d),
                      ],
                      apoio:
                          'Com o acesso master você entra direto, com todas as permissões.',
                    ),
                    _secao(
                      p,
                      'Usuários',
                      [for (final m in painel.membros) _membro(p, painel, m)],
                      acao: TextButton.icon(
                        onPressed: abrirNovoUsuario,
                        icon: const Icon(Icons.person_add_alt_1, size: 18),
                        label: const Text('Novo usuário'),
                      ),
                    ),
                    _secao(p, 'Convites esperando resposta', [
                      if (pendentes.isEmpty)
                        _vazio(p, 'Nenhum convite esperando.'),
                      for (final c in pendentes) _convite(p, c),
                    ]),
                  ],
                ),
              ),
            )
          ],
        );
      },
    );
  }

  Widget _membro(OmniaPalette p, Painel painel, Membro m) {
    final sou = m.id == painel.euId;
    final nivel = kOmniaNiveis[m.nivel] ?? m.nivel;
    return _linha(
      p,
      '${m.nome} (${m.usuario})',
      m.ativo ? nivel : '$nivel, desativado',
      inicio: CircleAvatar(
        radius: 16,
        backgroundColor: p.primarySoft,
        child: Text(m.nome.isEmpty ? '?' : m.nome[0].toUpperCase(),
            style:
                TextStyle(color: p.primaryText, fontWeight: FontWeight.w600)),
      ),
      menu: [
        _item('Editar', () => abrirEditarUsuario(m),
            icone: Icons.edit_outlined),
        _item('Trocar senha', () => abrirTrocarSenha(m),
            icone: Icons.password_outlined),
        if (!sou && m.ativo)
          _item('Desativar', () async {
            if (await confirmarNaRede(
                'Desativar ${m.usuario}',
                'A pessoa não consegue mais entrar com esse usuário.',
                'Desativar')) {
              await _feito(_rede.desativarMembro(m.id), 'Usuário desativado');
            }
          }, icone: Icons.block_outlined),
      ],
    );
  }

  Widget _dispositivo(OmniaPalette p, DispositivoRede d) {
    final (situacao, nivel) = situacaoAcesso(d);
    final quem = d.membroUsuario ?? 'sem pessoa';
    final partes = <String>[
      quem,
      if (d.compartilhaPastas) 'compartilha as pastas',
      vistoEm(d.vistoEm),
    ];
    final cor = nivel == 0 ? p.ok : (nivel == 1 ? p.warn : p.muted);
    return _linha(
      p,
      d.nomeMostrado,
      partes.join(', '),
      sub2: situacao,
      corSub2: cor,
      inicio: Icon(
          d.tipo == 'android' ? Icons.phone_android : Icons.computer_outlined,
          color: cor,
          size: 22,
          semanticLabel: situacao),
      fim: Padding(
        padding: const EdgeInsets.only(left: OmniaUi.s2),
        child: Tooltip(
          message: d.acessoMaster
              ? 'Ver e controlar a tela de ${d.nomeMostrado}'
              : situacao,
          child: OutlinedButton.icon(
            onPressed:
                d.acessoMaster ? () => connect(context, d.rustdeskId) : null,
            icon: const Icon(Icons.desktop_windows_outlined, size: 18),
            label: const Text('Acessar'),
          ),
        ),
      ),
      menu: [
        if (d.acessoMaster) ...[
          _item('Transferir arquivos',
              () => connect(context, d.rustdeskId, isFileTransfer: true),
              icone: Icons.drive_folder_upload_outlined),
          _item('Ver a senha de acesso', () => abrirVerSenha(d),
              icone: Icons.key_outlined),
          const PopupMenuDivider(),
        ],
        _item('Renomear', () => abrirRenomear(d), icone: Icons.edit_outlined),
        _item('Trocar usuário', () => abrirTrocarUsuario(d),
            icone: Icons.manage_accounts_outlined),
        _item(
            d.compartilhaPastas
                ? 'Parar de compartilhar as pastas'
                : 'Compartilhar as pastas da rede', () async {
          await _feito(
              _rede.definirCompartilha(d.id, !d.compartilhaPastas),
              d.compartilhaPastas
                  ? '${d.nomeMostrado} não compartilha mais as pastas'
                  : '${d.nomeMostrado} agora compartilha as pastas');
        }, icone: Icons.folder_shared_outlined),
        const PopupMenuDivider(),
        _item('Remover da rede', () async {
          if (await confirmarNaRede(
              'Remover ${d.nomeMostrado} da rede',
              'O computador sai da rede e o acesso master dele é apagado. Para voltar, convide de novo.',
              'Remover')) {
            await _feito(
                _rede.removerAparelho(d.id), 'Computador removido da rede');
          }
        }, icone: Icons.remove_circle_outline),
        _item('Liberar este ID', () async {
          if (await confirmarNaRede(
              'Liberar o ID ${d.rustdeskId}',
              'Use quando o computador foi formatado. Ele sai da rede e registra '
                  'de novo ao abrir o OMNIA.',
              'Liberar')) {
            await _feito(_rede.liberarId(d.rustdeskId), 'ID liberado');
          }
        }, icone: Icons.restart_alt),
      ],
    );
  }

  Widget _convite(OmniaPalette p, ConviteEnviado c) {
    final quem = c.usuario ?? 'sem pessoa';
    final situacao = c.destinoRegistrado
        ? 'esperando a resposta'
        : 'aguardando o computador abrir o OMNIA';
    return _linha(
      p,
      'ID ${c.rustdeskIdDestino}',
      '$quem, $situacao${c.compartilhaPastas ? ', compartilha as pastas' : ''}',
      fim: TextButton(
        onPressed: () async {
          if (await confirmarNaRede(
              'Cancelar o convite',
              'O computador ${c.rustdeskIdDestino} não vai mais ver este convite.',
              'Cancelar convite')) {
            await _feito(_rede.cancelarConvite(c.id), 'Convite cancelado');
          }
        },
        child: const Text('Cancelar'),
      ),
    );
  }
}
