import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_hbb/omnia/widgets/pastas_lista.dart';
import 'package:flutter_test/flutter_test.dart';

DispositivoRede pc({bool acesso = true, bool servico = true}) => DispositivoRede(
      id: 'd',
      rustdeskId: '1',
      apelido: '',
      nomeOriginal: 'PC',
      tipo: 'windows',
      membroId: null,
      membroUsuario: null,
      compartilhaPastas: false,
      vistoEm: null,
      acessoMaster: acesso,
      servicoAtivo: servico,
    );

Widget app(Widget filho) =>
    MaterialApp(home: Scaffold(body: SizedBox(width: 420, child: filho)));

void main() {
  test('situacaoAcesso: pronto, sem administrador e aguardando', () {
    expect(situacaoAcesso(pc()), ('Acesso master pronto', 0));
    expect(situacaoAcesso(pc(servico: false)).$2, 1);
    expect(situacaoAcesso(pc(servico: false)).$1, contains('administrador'));
    expect(situacaoAcesso(pc(acesso: false)), ('Aguardando abrir o OMNIA novo', 2));
  });

  testWidgets('lista mostra letra, nome e situação; só a ligada abre', (t) async {
    final abertas = <String>[];
    await t.pumpWidget(app(OmniaPastasLista(
      pastas: const [
        PastaNaLista('Documentos', 'Z:', true),
        PastaNaLista('Fortes', 'Y:', false, 'erro 53'),
      ],
      onAbrir: (p) => abertas.add(p.pasta),
    )));
    expect(find.text('Z'), findsOneWidget);
    expect(find.text('Documentos'), findsOneWidget);
    expect(find.text('Conectada'), findsOneWidget);
    expect(find.text('Não conectada, erro 53'), findsOneWidget);

    await t.tap(find.text('Documentos'));
    await t.tap(find.text('Fortes'));
    expect(abertas, ['Documentos']);
  });

  testWidgets('linha clicável tem nome acessível e 44 px de altura', (t) async {
    final h = t.ensureSemantics();
    await t.pumpWidget(app(OmniaPastasLista(
      pastas: const [PastaNaLista('Documentos', 'Z:', true)],
      onAbrir: (_) {},
    )));
    expect(find.bySemanticsLabel('Abrir Documentos (Z:) no Explorador'),
        findsOneWidget);
    final altura = t.getSize(find.byType(InkWell)).height;
    expect(altura, greaterThanOrEqualTo(44));
    h.dispose();
  });
}
