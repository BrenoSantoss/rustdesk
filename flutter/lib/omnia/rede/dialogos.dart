// OMNIA: janelas da rede intranet (criar rede, entrar como master, convidar,
// usuários, renomear e confirmar). Usam o gerenciador de janelas do app.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/omnia/intranet.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_hbb/omnia/rede/widgets.dart';

OmniaRede get _rede => OmniaRedeApp.rede;

const Map<String, String> kOmniaNiveis = {
  'master': 'Master',
  'tecnico': 'Técnico',
  'usuario': 'Usuário',
};

Widget _erros(BuildContext context, List<String> erros) {
  final cor = OmniaPalette.of(context).off;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final e in erros)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(e, style: TextStyle(color: cor, fontSize: 12.5)),
        ),
    ],
  );
}

Widget _campo(TextEditingController c, String rotulo,
    {bool senha = false,
    bool foco = false,
    String? ajuda,
    ValueChanged<String>? enviar}) {
  return TextField(
    controller: c,
    obscureText: senha,
    autofocus: foco,
    decoration:
        InputDecoration(labelText: rotulo, helperText: ajuda, helperMaxLines: 3),
    onSubmitted: enviar,
  );
}

Widget _nivel(String valor, ValueChanged<String> mudou) {
  return DropdownButton<String>(
    value: valor,
    isExpanded: true,
    onChanged: (v) {
      if (v != null) mudou(v);
    },
    items: [
      for (final e in kOmniaNiveis.entries)
        DropdownMenuItem(value: e.key, child: Text(e.value)),
    ],
  );
}

void abrirCriarRede() {
  final nomeRede = TextEditingController();
  final nome = TextEditingController();
  final usuario = TextEditingController();
  final senha = TextEditingController();
  final repete = TextEditingController();
  var lembrar = true;
  var erros = <String>[];
  var salvando = false;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> salvar() async {
      if (salvando) return;
      final u = normalizarUsuario(usuario.text);
      final problemaRede = validarNomeRede(nomeRede.text);
      final problemaUsuario = validarUsuario(u);
      final achados = <String>[
        if (problemaRede != null) problemaRede,
        if (nome.text.trim().isEmpty) 'Digite o seu nome.',
        if (problemaUsuario != null) problemaUsuario,
        ...problemasSenha(senha.text, repete.text),
      ];
      if (achados.isNotEmpty) {
        setState(() => erros = achados);
        return;
      }
      setState(() {
        salvando = true;
        erros = [];
      });
      final msg = await _rede.criarRede(
          nomeRede: nomeRede.text,
          usuario: u,
          nome: nome.text,
          senha: senha.text,
          lembrar: lembrar);
      if (msg != null) {
        setState(() {
          salvando = false;
          erros = [msg];
        });
        return;
      }
      close();
      showToast('Rede criada');
    }

    return CustomAlertDialog(
      title: const Text('Criar rede intranet'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Este computador vira o do master. Depois você cria os '
                'usuários e convida os computadores pela lista.'),
            const SizedBox(height: 8),
            _campo(nomeRede, 'Nome da rede', foco: true, ajuda: 'Ex.: GS'),
            _campo(nome, 'Seu nome'),
            _campo(usuario, 'Seu usuário de master',
                ajuda: 'Letras sem acento, números, ponto, hífen ou sublinhado'),
            _campo(senha, 'Senha',
                senha: true,
                ajuda: '8 ou mais caracteres, com maiúscula, minúscula e número'),
            _campo(repete, 'Repita a senha', senha: true, enviar: (_) => salvar()),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: lembrar,
              onChanged: (v) => setState(() => lembrar = v ?? true),
              title: const Text('Lembrar neste computador'),
            ),
            _erros(context, erros),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
        dialogButton('Criar rede', onPressed: salvando ? null : salvar),
      ],
      onSubmit: salvar,
      onCancel: () => close(),
    );
  });
}

void abrirEntrarMaster() {
  final usuario = TextEditingController();
  final senha = TextEditingController();
  var lembrar = true;
  var erros = <String>[];
  var entrando = false;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> entrar() async {
      if (entrando) return;
      if (usuario.text.trim().isEmpty || senha.text.isEmpty) {
        setState(() => erros = ['Digite o usuário e a senha.']);
        return;
      }
      setState(() {
        entrando = true;
        erros = [];
      });
      final msg =
          await _rede.entrarMaster(usuario.text, senha.text, lembrar: lembrar);
      if (msg != null) {
        setState(() {
          entrando = false;
          erros = [msg];
        });
        return;
      }
      close();
    }

    return CustomAlertDialog(
      title: const Text('Entrar como master'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _campo(usuario, 'Usuário', foco: true),
            _campo(senha, 'Senha', senha: true, enviar: (_) => entrar()),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: lembrar,
              onChanged: (v) => setState(() => lembrar = v ?? true),
              title: const Text('Lembrar neste computador'),
            ),
            _erros(context, erros),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
        dialogButton('Entrar', onPressed: entrando ? null : entrar),
      ],
      onSubmit: entrar,
      onCancel: () => close(),
    );
  });
}

Future<void> abrirConvidar(String rustdeskId, String nome) async {
  if (!_rede.masterLogado) {
    abrirEntrarMaster();
    return;
  }
  if (_rede.painel == null) await _rede.atualizarPainel();
  final painel = _rede.painel;
  if (painel == null) {
    showToast(_rede.aviso ?? mensagemErro('sem_contato'));
    return;
  }
  String? erro;
  var enviando = false;
  gFFI.dialogManager.show((setState, close, context) {
    return CustomAlertDialog(
      title: Text('Convidar $nome para a rede ${painel.redeNome}'),
      content: SizedBox(
        width: 420,
        child: ConvidarFormulario(
          nomeComputador: nome,
          rustdeskId: rustdeskId,
          membros: painel.membros,
          servidorAtual: painel.servidorDasPastas,
          ocupado: enviando,
          erro: erro,
          onEnviar: (membroId, pastas) async {
            setState(() {
              enviando = true;
              erro = null;
            });
            final msg = await _rede.convidar(rustdeskId,
                membroId: membroId, compartilhaPastas: pastas);
            if (msg != null) {
              setState(() {
                enviando = false;
                erro = msg;
              });
              return;
            }
            close();
            showToast('Convite enviado');
          },
          onCancelar: () => close(),
        ),
      ),
      onCancel: () => close(),
    );
  });
}

void abrirNovoUsuario() {
  final nome = TextEditingController();
  final usuario = TextEditingController();
  final senha = TextEditingController();
  final repete = TextEditingController();
  var nivel = 'usuario';
  var erros = <String>[];
  var salvando = false;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> salvar() async {
      if (salvando) return;
      final u = normalizarUsuario(usuario.text);
      final problemaUsuario = validarUsuario(u);
      final achados = <String>[
        if (nome.text.trim().isEmpty) 'Digite o nome da pessoa.',
        if (problemaUsuario != null) problemaUsuario,
        ...problemasSenha(senha.text, repete.text),
      ];
      if (achados.isNotEmpty) {
        setState(() => erros = achados);
        return;
      }
      setState(() {
        salvando = true;
        erros = [];
      });
      final msg = await _rede.criarUsuario(
          usuario: u, nome: nome.text, nivel: nivel, senha: senha.text);
      if (msg != null) {
        setState(() {
          salvando = false;
          erros = [msg];
        });
        return;
      }
      close();
      showToast('Usuário criado');
    }

    return CustomAlertDialog(
      title: const Text('Novo usuário'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _campo(nome, 'Nome', foco: true),
            _campo(usuario, 'Usuário',
                ajuda: 'Letras sem acento, números, ponto, hífen ou sublinhado'),
            const SizedBox(height: 8),
            _nivel(nivel, (v) => setState(() => nivel = v)),
            _campo(senha, 'Senha',
                senha: true,
                ajuda: '8 ou mais caracteres, com maiúscula, minúscula e número'),
            _campo(repete, 'Repita a senha', senha: true, enviar: (_) => salvar()),
            _erros(context, erros),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
        dialogButton('Criar usuário', onPressed: salvando ? null : salvar),
      ],
      onSubmit: salvar,
      onCancel: () => close(),
    );
  });
}

void abrirEditarUsuario(Membro m) {
  final nome = TextEditingController(text: m.nome);
  var nivel = kOmniaNiveis.containsKey(m.nivel) ? m.nivel : 'usuario';
  var erros = <String>[];
  var salvando = false;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> salvar() async {
      if (salvando) return;
      if (nome.text.trim().isEmpty) {
        setState(() => erros = ['Digite o nome da pessoa.']);
        return;
      }
      setState(() {
        salvando = true;
        erros = [];
      });
      final msg = await _rede.editarMembro(m.id, nome: nome.text, nivel: nivel);
      if (msg != null) {
        setState(() {
          salvando = false;
          erros = [msg];
        });
        return;
      }
      close();
      showToast('Usuário salvo');
    }

    return CustomAlertDialog(
      title: Text('Editar ${m.usuario}'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _campo(nome, 'Nome', foco: true, enviar: (_) => salvar()),
            const SizedBox(height: 8),
            _nivel(nivel, (v) => setState(() => nivel = v)),
            _erros(context, erros),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
        dialogButton('Salvar', onPressed: salvando ? null : salvar),
      ],
      onSubmit: salvar,
      onCancel: () => close(),
    );
  });
}

void abrirTrocarSenha(Membro m) {
  final senha = TextEditingController();
  final repete = TextEditingController();
  var erros = <String>[];
  var salvando = false;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> salvar() async {
      if (salvando) return;
      final achados = problemasSenha(senha.text, repete.text);
      if (achados.isNotEmpty) {
        setState(() => erros = achados);
        return;
      }
      setState(() {
        salvando = true;
        erros = [];
      });
      final msg = await _rede.trocarSenha(m.id, senha.text);
      if (msg != null) {
        setState(() {
          salvando = false;
          erros = [msg];
        });
        return;
      }
      close();
      showToast('Senha trocada');
    }

    return CustomAlertDialog(
      title: Text('Trocar a senha de ${m.usuario}'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _campo(senha, 'Senha nova',
                senha: true,
                foco: true,
                ajuda: '8 ou mais caracteres, com maiúscula, minúscula e número'),
            _campo(repete, 'Repita a senha', senha: true, enviar: (_) => salvar()),
            _erros(context, erros),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
        dialogButton('Trocar senha', onPressed: salvando ? null : salvar),
      ],
      onSubmit: salvar,
      onCancel: () => close(),
    );
  });
}

void abrirRenomear(DispositivoRede d) {
  final apelido = TextEditingController(text: d.apelido);
  var erros = <String>[];
  var salvando = false;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> salvar() async {
      if (salvando) return;
      setState(() {
        salvando = true;
        erros = [];
      });
      final msg = await _rede.renomear(d.id, apelido.text);
      if (msg != null) {
        setState(() {
          salvando = false;
          erros = [msg];
        });
        return;
      }
      close();
    }

    return CustomAlertDialog(
      title: Text('Renomear ${d.nomeOriginal.isEmpty ? d.rustdeskId : d.nomeOriginal}'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _campo(apelido, 'Nome na rede',
                foco: true,
                ajuda: 'Vazio volta ao nome do Windows',
                enviar: (_) => salvar()),
            _erros(context, erros),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
        dialogButton('Salvar', onPressed: salvando ? null : salvar),
      ],
      onSubmit: salvar,
      onCancel: () => close(),
    );
  });
}

/// "Arquivos do servidor": as pastas que o servidor da rede compartilha. Um
/// clique abre a pasta no Explorador. No próprio servidor, mostra as dele.
void abrirPastasDoServidor() {
  final souServidor = _rede.estado?.compartilhaPastas == true;
  var carregando = !souServidor;
  var aberto = true;
  var pediu = false;
  String? erro;
  gFFI.dialogManager.show((setState, close, context) {
    void fechar() {
      aberto = false;
      close();
    }

    if (!souServidor && !pediu) {
      pediu = true;
      _rede.carregarPastas().then((msg) {
        if (aberto) {
          setState(() {
            carregando = false;
            erro = msg;
          });
        }
      });
    }
    final pastas = souServidor
        ? PastasDaRede(
            servidorId: '',
            servidorNome: 'Este computador',
            ipLan: '',
            pastas: _rede.minhasPastas)
        : _rede.pastasDaRede;
    return CustomAlertDialog(
      title: const Text('Arquivos do servidor'),
      content: SizedBox(
        width: 420,
        child: PastasServidorLista(
          pastas: pastas,
          carregando: carregando,
          erro: erro,
          titulo: souServidor
              ? 'Este computador compartilha as pastas da rede'
              : null,
          onAbrir: (pasta) async {
            final msg = await Omnia.abrirPasta(context, pasta,
                ipLan: _rede.pastasDaRede?.ipLan ?? '',
                souOServidor: souServidor);
            if (msg != null && aberto) setState(() => erro = msg);
          },
        ),
      ),
      actions: [dialogButton('Fechar', onPressed: fechar)],
      onCancel: fechar,
    );
  });
}

/// Master: troca quem usa um computador da rede.
void abrirTrocarUsuario(DispositivoRede d) {
  final painel = _rede.painel;
  if (painel == null) return;
  String? escolhido = d.membroId;
  String? erro;
  var salvando = false;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> salvar() async {
      if (salvando) return;
      setState(() {
        salvando = true;
        erro = null;
      });
      final msg = await _rede.definirUsuario(d.id, escolhido);
      if (msg != null) {
        setState(() {
          salvando = false;
          erro = msg;
        });
        return;
      }
      close();
      showToast('Usuário trocado');
    }

    return CustomAlertDialog(
      title: Text('Quem usa ${d.nomeMostrado}'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EscolhaDeUsuario(
              membros: painel.membros,
              valor: escolhido,
              habilitado: !salvando,
              onMudar: (v) => setState(() => escolhido = v),
            ),
            _erros(context, erro == null ? const [] : [erro!]),
          ],
        ),
      ),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
        dialogButton('Salvar', onPressed: salvando ? null : salvar),
      ],
      onSubmit: salvar,
      onCancel: () => close(),
    );
  });
}

/// Master: mostra a senha do acesso master de um computador, para entrar
/// nele de outro aparelho. A senha fica escondida até pedir para ver.
void abrirVerSenha(DispositivoRede d) {
  String? senha;
  String? erro;
  var carregando = true;
  var visivel = false;
  var pediu = false;
  var aberto = true;
  gFFI.dialogManager.show((setState, close, context) {
    void fechar() {
      aberto = false;
      close();
    }

    if (!pediu) {
      pediu = true;
      _rede.verSenha(d.rustdeskId).then((r) {
        if (!aberto) return;
        setState(() {
          carregando = false;
          senha = r.$1;
          erro = r.$2;
        });
      });
    }
    final p = OmniaPalette.of(context);
    final Widget corpo;
    if (carregando) {
      corpo = const LinearProgressIndicator();
    } else if (senha == null) {
      corpo = Text(erro ?? 'Não deu para ler a senha.',
          style: TextStyle(color: p.off));
    } else {
      corpo = Container(
        padding: const EdgeInsets.fromLTRB(OmniaUi.s3, 6, OmniaUi.s1, 6),
        decoration: BoxDecoration(
          color: p.panel2,
          borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
        ),
        child: Row(children: [
          Expanded(
            child: SelectableText(
              visivel ? senha! : '•' * senha!.length,
              style: TextStyle(
                  fontSize: 15, letterSpacing: 1.2, color: p.text),
            ),
          ),
          IconButton(
            tooltip: visivel ? 'Esconder' : 'Mostrar',
            icon: Icon(visivel
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined),
            onPressed: () => setState(() => visivel = !visivel),
          ),
          IconButton(
            tooltip: 'Copiar',
            icon: const Icon(Icons.copy_outlined),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: senha!));
              showToast('Senha copiada');
            },
          ),
        ]),
      );
    }
    return CustomAlertDialog(
      title: Text('Senha de ${d.nomeMostrado}'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                'Use em outro aparelho, com o ID ${d.rustdeskId}. No seu OMNIA de master não precisa: ele entra sozinho.',
                style: OmniaUi.apoio(p)),
            const SizedBox(height: OmniaUi.s3),
            corpo,
          ],
        ),
      ),
      actions: [dialogButton('Fechar', onPressed: fechar)],
      onCancel: fechar,
    );
  });
}

/// Pergunta antes de uma ação que tira alguém ou algo da rede.
Future<bool> confirmarNaRede(String titulo, String texto, String botao) async {
  final r = await gFFI.dialogManager.show<bool>((setState, close, context) {
    return CustomAlertDialog(
      title: Text(titulo),
      content: SizedBox(width: 360, child: Text(texto)),
      actions: [
        dialogButton('Cancelar', onPressed: () => close(false), isOutline: true),
        dialogButton(botao, onPressed: () => close(true)),
      ],
      onSubmit: () => close(true),
      onCancel: () => close(false),
    );
  });
  return r == true;
}
