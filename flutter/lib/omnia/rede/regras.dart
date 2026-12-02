// OMNIA: regras da rede intranet (usuário, senha, convite, mensagens).
// Sem dependência do app, para testar com `flutter test`.

import 'dart:convert';
import 'dart:math';

import 'package:flutter_hbb/omnia/rede/modelos.dart';

final RegExp _usuarioValido = RegExp(r'^[a-z0-9._-]{3,32}$');
final RegExp _caracteresValidos = RegExp(r'^[a-z0-9._-]*$');

/// Apara e passa para minúsculas, como o cadastro guarda.
String normalizarUsuario(String s) => s.trim().toLowerCase();

/// null se o usuário (já normalizado) está ok; senão, a mensagem.
String? validarUsuario(String s) {
  if (s.contains(' ')) return 'O usuário não pode ter espaço.';
  if (s.length < 3 || s.length > 32) {
    return 'O usuário precisa ter de 3 a 32 caracteres.';
  }
  if (!_caracteresValidos.hasMatch(s) || !_usuarioValido.hasMatch(s)) {
    return 'Use só letras sem acento, números, ponto, hífen ou sublinhado.';
  }
  return null;
}

String? validarNomeRede(String s) {
  final t = s.trim();
  if (t.length < 2 || t.length > 40) {
    return 'O nome da rede precisa ter de 2 a 40 caracteres.';
  }
  return null;
}

/// As mesmas regras da senha fixa do app. Espaços nas pontas não contam;
/// quem chama manda a senha aparada.
List<String> problemasSenha(String senha, String confirmacao) {
  final s = senha.trim();
  final problemas = <String>[];
  if (s.length < 8) problemas.add('A senha precisa de pelo menos 8 caracteres');
  if (!RegExp(r'\d').hasMatch(s)) problemas.add('A senha precisa de um número');
  if (!RegExp(r'[A-Z]').hasMatch(s)) {
    problemas.add('A senha precisa de uma letra maiúscula');
  }
  if (!RegExp(r'[a-z]').hasMatch(s)) {
    problemas.add('A senha precisa de uma letra minúscula');
  }
  if (confirmacao.trim() != s) problemas.add('As duas senhas não são iguais');
  return problemas;
}

/// O login do Supabase pede e-mail; cada usuário vira um e-mail sintético.
String emailSintetico(String usuario, String redeId) =>
    '$usuario@$redeId.omnia.invalid';

/// Token do aparelho: 32 bytes aleatórios em base64url, sem "=" (43 letras).
String gerarToken([Random? r]) {
  final rnd = r ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => rnd.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// Situação do acesso master de um computador, para a lista do master.
/// (texto, nível): 0 = pronto, 1 = entra sem administrador (OMNIA não
/// instalado nele), 2 = ainda não liberado.
(String, int) situacaoAcesso(DispositivoRede d) {
  if (!d.acessoMaster) return ('Aguardando abrir o OMNIA novo', 2);
  if (!d.servicoAtivo) {
    return ('Acesso sem administrador: o OMNIA dele não está instalado', 1);
  }
  return ('Acesso master pronto', 0);
}

const String _kLetrasSenha =
    'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';

/// Senha de acesso master de um computador: 24 letras e números (sem os que
/// se confundem, como O e 0), sempre com maiúscula, minúscula e número.
String gerarSenhaAcesso([Random? r]) {
  final rnd = r ?? Random.secure();
  while (true) {
    final s = List.generate(
        24, (_) => _kLetrasSenha[rnd.nextInt(_kLetrasSenha.length)]).join();
    if (RegExp(r'[A-Z]').hasMatch(s) &&
        RegExp(r'[a-z]').hasMatch(s) &&
        RegExp(r'\d').hasMatch(s)) {
      return s;
    }
  }
}

/// Dados de um compartilhamento no registro (linhas "Chave=valor"): só os
/// de disco (Type=0, ou sem tipo) são pastas; impressoras e especiais não.
bool compartilhamentoDeDisco(String dados) {
  for (final linha in dados.split(RegExp(r'[\r\n\x00]+'))) {
    final t = linha.trim();
    if (t.toLowerCase().startsWith('type=')) {
      return int.tryParse(t.substring(5).trim()) == 0;
    }
  }
  return true;
}

/// Nomes das pastas compartilhadas, um por linha (saída do Win32_Share).
/// Tira linhas vazias, compartilhamentos administrativos (terminam em $) e
/// repetidos.
List<String> lerCompartilhamentos(String saida) {
  final vistos = <String>{};
  final lista = <String>[];
  for (final linha in saida.split(RegExp(r'\r?\n'))) {
    final nome = linha.trim();
    if (nome.isEmpty || nome.endsWith(r'$')) continue;
    if (vistos.add(nome.toLowerCase())) lista.add(nome);
  }
  return lista;
}

/// IP da rede local preferido: 192.168.x, depois 10.x, depois 172.16–31.x.
/// Vazio se nenhum IP é de rede local.
String ipLanPreferido(List<String> ips) {
  int prioridade(String ip) {
    final p = ip.split('.').map(int.tryParse).toList();
    if (p.length != 4 || p.contains(null)) return 0;
    if (p[0] == 192 && p[1] == 168) return 3;
    if (p[0] == 10) return 2;
    if (p[0] == 172 && p[1]! >= 16 && p[1]! <= 31) return 1;
    return 0;
  }

  var melhor = '';
  var nota = 0;
  for (final ip in ips) {
    final n = prioridade(ip.trim());
    if (n > nota) {
      nota = n;
      melhor = ip.trim();
    }
  }
  return melhor;
}

/// Caminho de rede de uma pasta: \\host\pasta.
String caminhoPasta(String host, String pasta) => '\\\\$host\\$pasta';

enum SituacaoConvidar { podeConvidar, naRede, pendente, souEu }

SituacaoConvidar situacaoConvidar(
    Painel p, String rustdeskId, String meuRustdeskId) {
  if (rustdeskId == meuRustdeskId) return SituacaoConvidar.souEu;
  if (p.noId(rustdeskId) != null) return SituacaoConvidar.naRede;
  if (p.pendentePara(rustdeskId) != null) return SituacaoConvidar.pendente;
  return SituacaoConvidar.podeConvidar;
}

const Map<String, String> _mensagens = {
  'token_invalido': 'A chave deste computador é inválida. Feche e abra o OMNIA.',
  'aparelho_nao_registrado':
      'Este computador ainda não está registrado. Feche e abra o OMNIA.',
  'ja_registrado':
      'Este computador já está registrado com outra chave. Peça ao master para liberar.',
  'convite_invalido': 'Este convite não vale mais.',
  'convite_expirado': 'Este convite venceu. Peça um novo ao master.',
  'pastas_em_outro':
      'Outro computador já compartilha as pastas da rede. Tire a marca dele antes.',
  'nao_autorizado': 'Só o master pode fazer isso.',
  'ja_na_rede': 'Este computador já está na rede.',
  'convite_pendente': 'Este computador já tem um convite esperando resposta.',
  'membro_invalido': 'Esse usuário não existe ou está desativado.',
  'id_invalido': 'O ID do computador é inválido.',
  'dispositivo_invalido': 'Esse computador não está na rede.',
  'nao_pode_mudar_master': 'O master não pode mudar o próprio nível.',
  'rede_ja_existe': 'Já existe uma rede neste cadastro.',
  'usuario_existe': 'Já existe um usuário com esse nome.',
  'nao_pode_desativar_master': 'O master não pode desativar a si mesmo.',
  'senha_fraca':
      'A senha precisa de 8 ou mais caracteres, com maiúscula, minúscula e número.',
  'usuario_invalido':
      'Use só letras sem acento, números, ponto, hífen ou sublinhado no usuário.',
  'nome_rede_invalido': 'O nome da rede precisa ter de 2 a 40 caracteres.',
  'nome_invalido': 'Digite o nome da pessoa.',
  'nivel_invalido': 'Escolha o nível: master, técnico ou usuário.',
  'email_recusado':
      'O cadastro recusou o login sintético. Avise o Breno para conferir o Supabase.',
  'erro_auth': 'O cadastro de logins não respondeu. Espere um pouco e repita.',
  'acao_invalida': 'O cadastro não reconheceu o pedido. Atualize o OMNIA.',
  'metodo_invalido': 'O cadastro não reconheceu o pedido. Atualize o OMNIA.',
  'erro_interno': 'O cadastro teve um problema. Espere um pouco e repita.',
  'sem_contato': 'Sem contato com o cadastro da rede.',
  'sessao_expirada': 'Entre de novo como master.',
  'usuario_ou_senha': 'Usuário ou senha errados.',
  'nao_compartilha':
      'Este computador não está marcado para compartilhar as pastas da rede.',
  'pastas_invalidas': 'A lista de pastas veio com um formato inválido.',
  'fora_da_rede': 'Este computador não está numa rede.',
  'senha_invalida': 'A senha de acesso veio com um formato inválido.',
  'sem_acesso_master':
      'Esse computador ainda não liberou o acesso master. Abra o OMNIA novo nele.',
};

/// Mensagem em português para um código de erro do cadastro.
String mensagemErro(String codigo) =>
    _mensagens[codigo] ?? 'Não deu certo ($codigo). Tente de novo.';
