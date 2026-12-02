// OMNIA: regras da "senha de acesso" (sem dependência do app, para testar).
//
// Com a senha de acesso, quem conecta neste computador entra direto, com
// todas as permissões e sem janela de aceite. O PIN abre as configurações
// de segurança do OMNIA sem pedir autorização do Windows. O PIN fica
// guardado de um jeito que dá para recuperar no próprio PC; por isso ele tem
// que ser diferente da senha de acesso, que fica só como resumo (hash).

/// Opções do OMNIA que liberam tudo para quem entra com a senha fixa:
/// aceita só pela senha, só a senha fixa vale, acesso total e sem a janela
/// de conexão na tela do computador acessado.
const Map<String, String> kFullAccessOptions = {
  'approve-mode': 'password',
  'verification-method': 'use-permanent-password',
  'access-mode': 'full',
  'allow-hide-cm': 'Y',
};

/// Opções do acesso master num computador da rede: entra só com a senha
/// fixa (que só o master lê no cadastro), acesso total, pode mudar as
/// configurações do OMNIA à distância, e a janela "conectado" continua
/// aparecendo para quem está no computador (sem precisar aceitar).
const Map<String, String> kMasterAccessOptions = {
  'approve-mode': 'password',
  'verification-method': 'use-permanent-password',
  'access-mode': 'full',
  'allow-remote-config-modification': 'Y',
  'allow-hide-cm': '',
};

/// Grava a senha do acesso master e as opções, nessa ordem. Devolve null se
/// deu certo, ou a mensagem. Sem a senha gravada, não muda nenhuma opção.
Future<String?> applyMasterAccess({
  required String password,
  required Future<bool> Function(String password) setPermanentPassword,
  required Future<void> Function(String key, String value) setOption,
}) async {
  if (!await setPermanentPassword(password)) {
    return 'O OMNIA não conseguiu gravar a senha do acesso master.';
  }
  for (final entry in kMasterAccessOptions.entries) {
    await setOption(entry.key, entry.value);
  }
  return null;
}

const int kAccessPasswordMinLength = 8;
const int kUnlockPinMinLength = 4;

/// Problemas da senha, da confirmação e do PIN, em português. Vazio = ok.
List<String> accessPasswordProblems(
    String password, String confirm, String pin) {
  final pass = password.trim();
  final pinT = pin.trim();
  final problems = <String>[];
  if (pass.length < kAccessPasswordMinLength) {
    problems.add(
        'A senha precisa de pelo menos $kAccessPasswordMinLength caracteres');
  }
  if (!RegExp(r'\d').hasMatch(pass)) {
    problems.add('A senha precisa de um número');
  }
  if (!RegExp(r'[A-Z]').hasMatch(pass)) {
    problems.add('A senha precisa de uma letra maiúscula');
  }
  if (!RegExp(r'[a-z]').hasMatch(pass)) {
    problems.add('A senha precisa de uma letra minúscula');
  }
  if (confirm.trim() != pass) {
    problems.add('As duas senhas não são iguais');
  }
  if (pinT.length < kUnlockPinMinLength) {
    problems.add('O PIN precisa de pelo menos $kUnlockPinMinLength caracteres');
  } else if (pinT == pass) {
    problems.add('Use um PIN diferente da senha');
  }
  return problems;
}

/// Grava a senha de acesso, o PIN e as opções, nessa ordem. Devolve null se
/// deu tudo certo, ou a mensagem para mostrar.
///
/// A ordem evita trancar o computador: as opções (que desligam a senha de
/// uso único) só mudam depois que a senha fixa foi gravada.
Future<String?> applyAccessPassword({
  required String password,
  required String pin,
  required Future<bool> Function(String password) setPermanentPassword,
  required String Function(String pin) setUnlockPin,
  required Future<void> Function(String key, String value) setOption,
}) async {
  if (!await setPermanentPassword(password.trim())) {
    return 'O OMNIA não conseguiu gravar a senha. Nada foi alterado.';
  }
  final pinError = setUnlockPin(pin.trim());
  if (pinError.isNotEmpty) {
    return 'A senha foi gravada, mas o PIN não ($pinError). '
        'As permissões continuam como estavam.';
  }
  for (final entry in kFullAccessOptions.entries) {
    await setOption(entry.key, entry.value);
  }
  return null;
}
