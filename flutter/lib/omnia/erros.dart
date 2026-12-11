// OMNIA: erros de conexão que a pessoa entende.
//
// O servidor público de encontro responde em inglês quando o computador de
// destino não está na internet ("the target device is offline or does not
// exist"). A caixa de erro mostrava esse texto cru. Aqui ele vira uma frase
// em português que diz o que houve e o que fazer.

const String kErroComputadorDesligado =
    'O computador está desligado ou sem internet. Tente de novo quando ele ligar.';
const String kErroIdNaoExiste = 'Esse ID não existe. Confira o número.';
const String kErroServidorDesligado =
    'O servidor das pastas está desligado ou sem internet. Tente de novo quando ele ligar.';

/// Texto em português para um erro de conexão conhecido; null para os
/// outros, que seguem a tradução de sempre.
String? textoDoErroDeConexao(String texto) {
  final t = texto.toLowerCase();
  if (t.contains('offline or does not exist') ||
      t.contains('remote desktop is offline')) {
    return kErroComputadorDesligado;
  }
  if (t.trim() == 'id does not exist' ||
      t.startsWith('id does not exist:')) {
    return kErroIdNaoExiste;
  }
  return null;
}
