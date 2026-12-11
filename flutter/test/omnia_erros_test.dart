// OMNIA: erros de conexão em português, sem o texto cru do servidor público.

import 'package:flutter_hbb/omnia/erros.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const desligado =
      'O computador está desligado ou sem internet. Tente de novo quando ele ligar.';

  test('a resposta do servidor público vira português', () {
    expect(
        textoDoErroDeConexao(
            'Failed to connect: the target device is offline or does not exist.: Please try later'),
        desligado);
  });

  test('o erro antigo de computador desligado também', () {
    expect(textoDoErroDeConexao('Remote desktop is offline'), desligado);
    expect(
        textoDoErroDeConexao('Remote desktop is offline: Please try later'),
        desligado);
  });

  test('ID que não existe pede para conferir o número', () {
    expect(textoDoErroDeConexao('ID does not exist'),
        'Esse ID não existe. Confira o número.');
  });

  test('o aviso do servidor das pastas diz o que fazer', () {
    expect(kErroServidorDesligado,
        'O servidor das pastas está desligado ou sem internet. Tente de novo quando ele ligar.');
  });

  test('os outros erros seguem a tradução de sempre', () {
    expect(textoDoErroDeConexao('Wrong Password'), isNull);
    expect(textoDoErroDeConexao('Connection Error'), isNull);
    expect(textoDoErroDeConexao(''), isNull);
  });
}
