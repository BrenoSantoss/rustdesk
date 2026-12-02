// OMNIA: janela "Senha de acesso" e o item dela no pé do menu.
//
// Uma senha por computador: quem conecta com ela entra direto, com todas as
// permissões e sem janela de aceite. Junto vai um PIN que abre as
// configurações de segurança sem o aviso do Windows. As regras ficam em
// access_password_rules.dart.

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/omnia/access_password_rules.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/rede_app.dart';
import 'package:get/get.dart';

class OmniaAccess {
  /// A senha de acesso está valendo: senha fixa gravada e só ela é aceita.
  static Future<bool> isSet() async {
    final passwordSet =
        (await bind.mainGetCommon(key: 'permanent-password-set')) == 'true';
    return passwordSet &&
        bind.mainGetOptionSync(key: 'verification-method') ==
            kFullAccessOptions['verification-method'];
  }

  /// Abre a janela. Se já existe um PIN, pede o PIN antes (sem o aviso do
  /// Windows). Num computador instalado que já tem senha fixa e ainda não
  /// tem PIN, pede a autorização do Windows uma única vez, como o app fazia.
  static Future<void> open({VoidCallback? onSaved}) async {
    final pin = bind.mainGetUnlockPin();
    if (pin.isNotEmpty && !isUnlockPinDisabled()) {
      checkUnlockPinDialog(pin, () => _show(onSaved));
      return;
    }
    final passwordSet =
        (await bind.mainGetCommon(key: 'permanent-password-set')) == 'true';
    if (bind.mainIsInstalled() && passwordSet) {
      if (!await callMainCheckSuperUserPermission()) return;
    }
    _show(onSaved);
  }

  static void _show(VoidCallback? onSaved) {
    final pass = TextEditingController();
    final confirm = TextEditingController();
    final pin = TextEditingController();
    var problems = <String>[];
    String? error;
    var saving = false;
    gFFI.dialogManager.show((setState, close, context) {
      Future<void> save() async {
        if (saving) return;
        final found =
            accessPasswordProblems(pass.text, confirm.text, pin.text);
        if (found.isNotEmpty) {
          setState(() {
            problems = found;
            error = null;
          });
          return;
        }
        setState(() {
          saving = true;
          problems = [];
          error = null;
        });
        final err = await applyAccessPassword(
          password: pass.text,
          pin: pin.text,
          setPermanentPassword: (p) =>
              bind.mainSetPermanentPasswordWithResult(password: p),
          setUnlockPin: (p) => bind.mainSetUnlockPin(pin: p),
          setOption: (k, v) => bind.mainSetOption(key: k, value: v),
        );
        if (err != null) {
          setState(() {
            saving = false;
            error = err;
          });
          return;
        }
        close();
        showToast('Senha de acesso salva');
        onSaved?.call();
      }

      final errorStyle = TextStyle(
          color: Theme.of(context).colorScheme.error, fontSize: 12.5);
      return CustomAlertDialog(
        title: const Text('Senha de acesso'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Quem conectar neste computador com esta senha entra direto, '
                  'com todas as permissões e sem janela de aceite na tela.'),
              const SizedBox(height: 12),
              TextField(
                controller: pass,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(
                    labelText: 'Senha de acesso',
                    helperText:
                        '8 ou mais caracteres, com maiúscula, minúscula e número'),
              ),
              TextField(
                controller: confirm,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Repita a senha'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: pin,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'PIN das configurações',
                    helperMaxLines: 3,
                    helperText:
                        'Abre as configurações do OMNIA neste computador sem o '
                        'aviso do Windows. Use um PIN diferente da senha.'),
                onSubmitted: (_) => save(),
              ),
              for (final p in problems)
                Text(p, style: errorStyle).marginOnly(top: 6),
              if (error != null)
                Text(error!, style: errorStyle).marginOnly(top: 8),
            ],
          ),
        ),
        actions: [
          dialogButton('Cancelar', onPressed: () => close(), isOutline: true),
          dialogButton('Salvar', onPressed: saving ? null : save),
        ],
        onSubmit: save,
        onCancel: () => close(),
      );
    });
  }
}

/// Item do pé do menu: mostra se a senha de acesso está ativa e abre a
/// janela para definir ou trocar.
class OmniaAccessRow extends StatefulWidget {
  const OmniaAccessRow({super.key});

  @override
  State<OmniaAccessRow> createState() => _OmniaAccessRowState();
}

class _OmniaAccessRowState extends State<OmniaAccessRow> {
  bool? _set;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final v = await OmniaAccess.isSet();
    if (mounted) setState(() => _set = v);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
        listenable: OmniaRedeApp.rede, builder: (context, _) => _linha(context));
  }

  Widget _linha(BuildContext context) {
    final p = OmniaPalette.of(context);
    // Na rede, a senha é a do acesso master: trocar aqui cortaria o master.
    if (OmniaRedeApp.rede.acessoMasterAtivo) {
      return Row(children: [
        Icon(Icons.verified_user_outlined, size: 14, color: p.railText),
        const SizedBox(width: 6),
        Expanded(
          child: Text('Acesso master ativo',
              style: TextStyle(fontSize: 12, color: p.railText)),
        ),
      ]);
    }
    final isSet = _set ?? false;
    return Row(children: [
      Expanded(
        child: Text(isSet ? 'Senha de acesso ativa' : 'Sem senha de acesso',
            style: TextStyle(fontSize: 12, color: p.railText)),
      ),
      InkWell(
        onTap: () => OmniaAccess.open(onSaved: _refresh),
        child: Text(isSet ? 'Trocar' : 'Definir',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.railTextOn,
                decoration: TextDecoration.underline,
                decorationColor: p.railTextOn)),
      ),
    ]);
  }
}
