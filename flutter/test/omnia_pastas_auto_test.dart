import 'package:flutter_hbb/omnia/rede/pastas_auto.dart';
import 'package:flutter_test/flutter_test.dart';

const saidaNetUse = '''
Novas conexões serão lembradas.


Status       Local     Remoto                    Rede

-------------------------------------------------------------------------------
OK           F:        \\\\SVC-SERVIDOR\\Fortes     Microsoft Windows Network
Indisponível Z:        \\\\192.168.15.3\\Documentos Microsoft Windows Network
             Y:        \\\\SVC\\Fotos RH            Rede Microsoft Windows
O comando foi concluído com êxito.
''';

void main() {
  test('letrasMapeadas lê o net use em português, com espaço no nome', () {
    expect(letrasMapeadas(saidaNetUse), {
      r'\\svc-servidor\fortes': 'F:',
      r'\\192.168.15.3\documentos': 'Z:',
      r'\\svc\fotos rh': 'Y:',
    });
  });

  test('letrasMapeadas sem unidades = vazio', () {
    expect(letrasMapeadas('Não há entradas na lista.'), isEmpty);
  });

  test('hostsDoServidor: nome primeiro, depois IP, sem vazios nem repetidos',
      () {
    expect(hostsDoServidor('SVC-SERVIDOR', '192.168.15.10'),
        ['SVC-SERVIDOR', '192.168.15.10']);
    expect(hostsDoServidor('', '192.168.15.10'), ['192.168.15.10']);
    expect(hostsDoServidor('10.0.0.1', '10.0.0.1'), ['10.0.0.1']);
  });

  test('pasta já ligada pelo nome ou pelo IP fica na mesma letra', () {
    final plano = planejarLetras(
      pastas: ['Fortes', 'Documentos'],
      hosts: ['SVC-SERVIDOR', '192.168.15.3'],
      mapeadas: letrasMapeadas(saidaNetUse),
      salvas: const {},
      ocupadas: const {'C:'},
    );
    expect(plano.map((p) => '${p.pasta}=${p.letra}=${p.jaLigada}'),
        ['Fortes=F:=true', 'Documentos=Z:=true']);
  });

  test('pasta nova usa a letra salva se estiver livre', () {
    final plano = planejarLetras(
      pastas: ['Documentos'],
      hosts: ['SVC'],
      mapeadas: const {},
      salvas: const {'Documentos': 'A:'},
      ocupadas: const {'C:'},
    );
    expect(plano.single.letra, 'A:');
    expect(plano.single.jaLigada, isFalse);
  });

  test('letra salva ocupada por outra unidade: pega a livre de Z: para trás',
      () {
    final plano = planejarLetras(
      pastas: ['Documentos', 'RH'],
      hosts: ['SVC'],
      mapeadas: const {r'\\outro\x': 'Z:'},
      salvas: const {'Documentos': 'Z:'},
      ocupadas: const {'C:', 'Y:'},
    );
    expect(
        plano.map((p) => '${p.pasta}=${p.letra}'), ['Documentos=X:', 'RH=W:']);
  });

  test('sem letra livre, a pasta fica sem letra', () {
    final todas = {for (final c in 'MNOPQRSTUVWXYZ'.split('')) '$c:'};
    final plano = planejarLetras(
      pastas: ['Documentos'],
      hosts: ['SVC'],
      mapeadas: const {},
      salvas: const {},
      ocupadas: todas,
    );
    expect(plano.single.letra, isNull);
  });

  test('textoDasLetras grava no formato Pasta=Letra', () {
    expect(
        textoDasLetras(const [
          PlanoPasta('Documentos', 'Z:', true),
          PlanoPasta('RH', null, false),
          PlanoPasta('Fortes', 'Y:', false),
        ]),
        'Documentos=Z:;Fortes=Y:');
  });

  test('codigoDoNetUse lê o "erro de sistema" em português e inglês', () {
    expect(
        codigoDoNetUse(
            'Erro de sistema 1223.\r\n\r\nA operação foi cancelada pelo usuário.'),
        1223);
    expect(codigoDoNetUse('System error 1326 has occurred.'), 1326);
    expect(codigoDoNetUse('O comando foi concluído com êxito.'), -1);
  });

  test('precisaDeLogin: 1223 (Windows quis perguntar e não pôde) pede login',
      () {
    for (final c in [5, 86, 1219, 1223, 1244, 1312, 1326, 2202]) {
      expect(precisaDeLogin(c), isTrue, reason: 'código $c');
    }
    expect(precisaDeLogin(53), isFalse);
    expect(precisaDeLogin(-1), isFalse);
  });

  test('lerLetrasSalvas lê o formato antigo e o novo', () {
    expect(lerLetrasSalvas('Documentos=A:;Fortes=f'),
        {'Documentos': 'A:', 'Fortes': 'F:'});
    expect(lerLetrasSalvas(''), isEmpty);
  });
}
