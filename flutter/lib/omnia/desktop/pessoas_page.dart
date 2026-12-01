// OMNIA: página "Pessoas e computadores" do master (Windows). Usuários,
// computadores da rede e convites esperando resposta. Atualiza a cada 20 s.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/dialogos.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';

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
      {Widget? acao}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: BoxDecoration(
        color: p.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(titulo,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600, color: p.text)),
            ),
            if (acao != null) acao,
          ]),
          const SizedBox(height: 4),
          ...linhas,
        ],
      ),
    );
  }

  Widget _linha(OmniaPalette p, String titulo, String sub,
      {Widget? fim, List<PopupMenuEntry<VoidCallback>>? menu}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo,
                style: TextStyle(fontWeight: FontWeight.w500, color: p.text)),
            Text(sub, style: TextStyle(fontSize: 12.5, color: p.muted)),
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
    );
  }

  PopupMenuItem<VoidCallback> _item(String texto, VoidCallback f) =>
      PopupMenuItem<VoidCallback>(value: f, child: Text(texto));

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
                  style: TextStyle(color: p.muted)),
              const SizedBox(height: 10),
              ElevatedButton(
                  onPressed: abrirEntrarMaster,
                  child: const Text('Entrar como master')),
            ]),
          );
        }
        if (painel == null) {
          return Center(
              child: Text(_rede.aviso ?? 'Carregando...',
                  style: TextStyle(color: p.muted)));
        }
        final pendentes = painel.convites.where((c) => c.pendente).toList();
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (_rede.aviso != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_rede.aviso!, style: TextStyle(color: p.warn)),
              ),
            _secao(
              p,
              'Usuários da rede ${painel.redeNome}',
              [for (final m in painel.membros) _membro(p, painel, m)],
              acao: TextButton.icon(
                onPressed: abrirNovoUsuario,
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('Novo usuário'),
              ),
            ),
            _secao(p, 'Computadores da rede', [
              if (painel.dispositivos.isEmpty)
                _linha(p, 'Nenhum computador ainda',
                    'Convide pela lista "Acessar outro computador" no Início.'),
              for (final d in painel.dispositivos) _dispositivo(p, d),
            ]),
            _secao(p, 'Convites esperando resposta', [
              if (pendentes.isEmpty)
                _linha(p, 'Nenhum convite esperando resposta', ''),
              for (final c in pendentes) _convite(p, c),
            ]),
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
      menu: [
        _item('Editar', () => abrirEditarUsuario(m)),
        _item('Trocar senha', () => abrirTrocarSenha(m)),
        if (!sou && m.ativo)
          _item('Desativar', () async {
            if (await confirmarNaRede('Desativar ${m.usuario}',
                'A pessoa não consegue mais entrar com esse usuário.', 'Desativar')) {
              await _feito(_rede.desativarMembro(m.id), 'Usuário desativado');
            }
          }),
      ],
    );
  }

  Widget _dispositivo(OmniaPalette p, DispositivoRede d) {
    final partes = <String>[
      'ID ${d.rustdeskId}',
      d.membroUsuario != null ? 'usado por ${d.membroUsuario}' : 'sem pessoa',
      if (d.compartilhaPastas) 'compartilha as pastas',
    ];
    return _linha(
      p,
      d.nomeMostrado,
      partes.join(', '),
      fim: Text(vistoEm(d.vistoEm),
          style: TextStyle(fontSize: 12, color: p.muted)),
      menu: [
        _item('Renomear', () => abrirRenomear(d)),
        _item('Trocar usuário', () => abrirTrocarUsuario(d)),
        _item(
            d.compartilhaPastas
                ? 'Parar de compartilhar as pastas'
                : 'Compartilhar as pastas da rede', () async {
          await _feito(
              _rede.definirCompartilha(d.id, !d.compartilhaPastas),
              d.compartilhaPastas
                  ? '${d.nomeMostrado} não compartilha mais as pastas'
                  : '${d.nomeMostrado} agora compartilha as pastas');
        }),
        _item('Remover da rede', () async {
          if (await confirmarNaRede('Remover ${d.nomeMostrado} da rede',
              'O computador sai da rede. Para voltar, convide de novo.', 'Remover')) {
            await _feito(_rede.removerAparelho(d.id), 'Computador removido da rede');
          }
        }),
        _item('Liberar este ID', () async {
          if (await confirmarNaRede('Liberar o ID ${d.rustdeskId}',
              'Use quando o computador foi formatado. Ele sai da rede e registra '
                  'de novo ao abrir o OMNIA.',
              'Liberar')) {
            await _feito(_rede.liberarId(d.rustdeskId), 'ID liberado');
          }
        }),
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
          if (await confirmarNaRede('Cancelar o convite',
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
