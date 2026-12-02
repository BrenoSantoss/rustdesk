// OMNIA: decide em qual letra cada pasta da rede fica, sem perguntar nada.
//
// Sem dependência do app nem do sistema, para testar: recebe a saída do
// "net use", as letras salvas e as ocupadas, e devolve o plano.

/// Letras que o OMNIA usa para as pastas, de Z: para trás.
const String kLetrasDasPastas = 'ZYXWVUTSRQPONM';

/// Uma pasta da rede e a letra dela. [letra] null = não sobrou letra livre.
class PlanoPasta {
  const PlanoPasta(this.pasta, this.letra, this.jaLigada);

  final String pasta;
  final String? letra;

  /// A pasta já estava ligada nessa letra (pelo nome ou pelo IP do servidor).
  final bool jaLigada;
}

const List<String> _nomesDaRede = [
  'Microsoft Windows Network',
  'Rede Microsoft Windows',
];

/// Lê a saída do "net use": {\\servidor\pasta (minúsculo): letra}.
Map<String, String> letrasMapeadas(String saida) {
  final mapa = <String, String>{};
  final linha = RegExp(r'\b([A-Za-z]):\s+(\\\\\S.*?)(?:\s{2,}|\s*$)');
  for (final l in saida.split(RegExp(r'\r?\n'))) {
    final m = linha.firstMatch(l);
    if (m == null) continue;
    var caminho = m.group(2)!.trim();
    for (final n in _nomesDaRede) {
      if (caminho.endsWith(' $n')) {
        caminho = caminho.substring(0, caminho.length - n.length - 1).trim();
      }
    }
    mapa[caminho.toLowerCase()] = '${m.group(1)!.toUpperCase()}:';
  }
  return mapa;
}

/// Nomes pelos quais o servidor pode ser alcançado: nome do Windows antes
/// (usa o login guardado), depois o IP. Sem vazios nem repetidos.
List<String> hostsDoServidor(String host, String ip) {
  final lista = <String>[];
  for (final h in [host.trim(), ip.trim()]) {
    if (h.isEmpty) continue;
    if (lista.any((x) => x.toLowerCase() == h.toLowerCase())) continue;
    lista.add(h);
  }
  return lista;
}

/// "Documentos=A:;Fortes=f" -> {Documentos: A:, Fortes: F:}
Map<String, String> lerLetrasSalvas(String texto) {
  final mapa = <String, String>{};
  for (final item in texto.split(';')) {
    final partes = item.split('=');
    if (partes.length != 2) continue;
    final pasta = partes[0].trim();
    var letra = partes[1].trim().toUpperCase();
    if (pasta.isEmpty || letra.isEmpty) continue;
    if (!letra.endsWith(':')) letra = '$letra:';
    mapa[pasta] = letra;
  }
  return mapa;
}

/// Letra de cada pasta: a que já está ligada nela; senão a salva, se livre;
/// senão a primeira livre de Z: para trás até M:.
List<PlanoPasta> planejarLetras({
  required List<String> pastas,
  required List<String> hosts,
  required Map<String, String> mapeadas,
  required Map<String, String> salvas,
  required Set<String> ocupadas,
}) {
  final usadas = <String>{
    ...ocupadas.map((l) => l.toUpperCase()),
    ...mapeadas.values,
  };
  final plano = <String, PlanoPasta>{};

  for (final pasta in pastas) {
    for (final h in hosts) {
      final letra = mapeadas['\\\\$h\\$pasta'.toLowerCase()];
      if (letra != null) {
        plano[pasta] = PlanoPasta(pasta, letra, true);
        break;
      }
    }
  }

  for (final pasta in pastas) {
    if (plano.containsKey(pasta)) continue;
    String? letra;
    final salva = salvas[pasta];
    if (salva != null && !usadas.contains(salva)) {
      letra = salva;
    } else {
      for (final c in kLetrasDasPastas.split('')) {
        if (!usadas.contains('$c:')) {
          letra = '$c:';
          break;
        }
      }
    }
    if (letra != null) usadas.add(letra);
    plano[pasta] = PlanoPasta(pasta, letra, false);
  }

  return [for (final p in pastas) plano[p]!];
}

/// Código do "Erro de sistema N" do net use (português ou inglês); -1 se não
/// houver.
int codigoDoNetUse(String saida) {
  final m =
      RegExp(r'(?:erro de sistema|system error)\s+(\d+)', caseSensitive: false)
          .firstMatch(saida);
  return m == null ? -1 : int.parse(m.group(1)!);
}

/// Erros do Windows que significam "falta usuário e senha" (ou estão
/// errados). O 1223 aparece quando o net use quis perguntar o login e não
/// tinha onde: pelo túnel o servidor é 127.0.0.1, que não tem login guardado.
const List<int> kErrosDeLogin = [5, 86, 1219, 1223, 1244, 1312, 1326, 2202];

bool precisaDeLogin(int codigo) => kErrosDeLogin.contains(codigo);

/// Plano -> "Documentos=Z:;Fortes=Y:" (pastas sem letra ficam de fora).
String textoDasLetras(List<PlanoPasta> plano) => plano
    .where((p) => p.letra != null)
    .map((p) => '${p.pasta}=${p.letra}')
    .join(';');
