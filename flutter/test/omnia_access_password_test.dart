import 'package:flutter_hbb/omnia/access_password_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('accessPasswordProblems', () {
    test('senha boa, repetida igual e PIN diferente: sem problemas', () {
      expect(accessPasswordProblems('Omnia2026', 'Omnia2026', '4321'), isEmpty);
    });

    test('regras da senha (as mesmas da senha fixa do app)', () {
      expect(accessPasswordProblems('Ab1', 'Ab1', '4321'),
          contains('A senha precisa de pelo menos 8 caracteres'));
      expect(accessPasswordProblems('Abcdefgh', 'Abcdefgh', '4321'),
          contains('A senha precisa de um número'));
      expect(accessPasswordProblems('abcdefg1', 'abcdefg1', '4321'),
          contains('A senha precisa de uma letra maiúscula'));
      expect(accessPasswordProblems('ABCDEFG1', 'ABCDEFG1', '4321'),
          contains('A senha precisa de uma letra minúscula'));
    });

    test('confirmação diferente', () {
      expect(accessPasswordProblems('Omnia2026', 'Omnia2027', '4321'),
          contains('As duas senhas não são iguais'));
    });

    test('PIN curto ou igual à senha', () {
      expect(accessPasswordProblems('Omnia2026', 'Omnia2026', '123'),
          contains('O PIN precisa de pelo menos 4 caracteres'));
      expect(accessPasswordProblems('Omnia2026', 'Omnia2026', 'Omnia2026'),
          contains('Use um PIN diferente da senha'));
    });

    test('espaços nas pontas não contam', () {
      expect(accessPasswordProblems(' Omnia2026 ', 'Omnia2026', ' 4321 '),
          isEmpty);
    });
  });

  test('opções que liberam tudo pela senha, sem janela', () {
    expect(kFullAccessOptions, {
      'approve-mode': 'password',
      'verification-method': 'use-permanent-password',
      'access-mode': 'full',
      'allow-hide-cm': 'Y',
    });
  });

  group('applyAccessPassword', () {
    late List<String> calls;
    late Map<String, String> options;

    setUp(() {
      calls = [];
      options = {};
    });

    Future<String?> run(
            {bool passwordOk = true, String pinError = ''}) =>
        applyAccessPassword(
          password: ' Omnia2026 ',
          pin: ' 4321 ',
          setPermanentPassword: (p) async {
            calls.add('senha:$p');
            return passwordOk;
          },
          setUnlockPin: (p) {
            calls.add('pin:$p');
            return pinError;
          },
          setOption: (k, v) async {
            calls.add('opcao:$k');
            options[k] = v;
          },
        );

    test('grava senha, depois PIN, depois as opções', () async {
      expect(await run(), isNull);
      expect(calls.take(2), ['senha:Omnia2026', 'pin:4321']);
      expect(options, kFullAccessOptions);
    });

    test('senha recusada: não mexe no PIN nem nas opções', () async {
      final err = await run(passwordOk: false);
      expect(err, 'O OMNIA não conseguiu gravar a senha. Nada foi alterado.');
      expect(calls, ['senha:Omnia2026']);
      expect(options, isEmpty);
    });

    test('PIN recusado: senha fica, opções não mudam', () async {
      final err = await run(pinError: 'Requires at least {4} characters');
      expect(err, startsWith('A senha foi gravada, mas o PIN não'));
      expect(options, isEmpty);
    });
  });
}
