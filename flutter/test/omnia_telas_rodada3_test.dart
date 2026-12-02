import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/regras.dart';
import 'package:flutter_hbb/omnia/widgets/acessar.dart';
import 'package:flutter_hbb/omnia/widgets/pastas_lista.dart';
import 'package:flutter_hbb/omnia/widgets/status_hero.dart';
import 'package:flutter_test/flutter_test.dart';

/// ElevatedButton.icon cria uma subclasse: byType sozinho não acha.
final botaoCheio = find.byWidgetPredicate((w) => w is ElevatedButton);

IntranetView visao(IntranetAction a) => IntranetView(
      headline: 'Conectado pela rede da empresa',
      tone: DotState.ok,
      checks: const [
        IntranetCheck(DotState.ok, 'Servidor ligado'),
        IntranetCheck(DotState.ok, 'Você está na empresa'),
        IntranetCheck(DotState.warn, 'Pastas da rede não conectadas'),
      ],
      primaryAction: a,
    );

DispositivoRede pc({bool acesso = true, bool servico = true}) =>
    DispositivoRede(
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
    expect(situacaoAcesso(pc(acesso: false)),
        ('Aguardando abrir o OMNIA novo', 2));
  });

  testWidgets('lista mostra letra, nome e situação; só a ligada abre',
      (t) async {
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

  test('idAgrupado agrupa de três em três a partir do fim, como o RustDesk',
      () {
    expect(idAgrupado('528128463'), '528 128 463');
    expect(idAgrupado('1416307752'), '1 416 307 752');
    expect(idAgrupado('servidor-1'), 'servidor-1');
  });

  testWidgets('topo: título grande, testes e "Conectar pastas" chama a ação',
      (t) async {
    var conectou = 0;
    await t.pumpWidget(app(OmniaStatusHero(
      view: visao(IntranetAction.connectFolder),
      onConectar: () => conectou++,
    )));
    expect(find.text('Conectado pela rede da empresa'), findsOneWidget);
    expect(find.text('Você está na empresa'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsNothing,
        reason: 'sem onConfigurar (rede automática) não há engrenagem');
    await t.tap(find.text('Conectar pastas'));
    expect(conectou, 1);
  });

  testWidgets('topo ocupado mostra "Conectando..." e desliga o botão',
      (t) async {
    await t.pumpWidget(app(OmniaStatusHero(
      view: visao(IntranetAction.connectFolder),
      ocupado: true,
      onConectar: () {},
    )));
    final b = t.widget<ElevatedButton>(
        find.ancestor(of: find.text('Conectando...'), matching: botaoCheio));
    expect(b.onPressed, isNull);
  });

  testWidgets('topo verificando e sem ação não mostra botão', (t) async {
    await t.pumpWidget(app(const OmniaStatusHero(view: null)));
    expect(find.text('Verificando a empresa...'), findsOneWidget);
    expect(botaoCheio, findsNothing);
    await t.pumpWidget(app(OmniaStatusHero(view: visao(IntranetAction.none))));
    expect(botaoCheio, findsNothing);
    // Conferência do próprio localizador: com ação ele acha o botão.
    await t.pumpWidget(app(OmniaStatusHero(
        view: visao(IntranetAction.connectFolder), onConectar: () {})));
    expect(botaoCheio, findsOneWidget);
  });

  testWidgets('unidade só abre quando conectada', (t) async {
    final abertas = <String>[];
    await t.pumpWidget(app(Wrap(children: [
      OmniaUnidade(
          pasta: const PastaNaLista('Documentos', 'Z:', true),
          onAbrir: (p) => abertas.add(p.pasta)),
      OmniaUnidade(
          pasta: const PastaNaLista('Fotos RH', 'X:', false),
          onAbrir: (p) => abertas.add(p.pasta)),
    ])));
    await t.tap(find.text('Documentos'));
    await t.tap(find.text('Fotos RH'));
    expect(abertas, ['Documentos']);
    expect(find.text('Não conectada'), findsOneWidget);
  });

  testWidgets('recente: toque abre e o ID aparece agrupado', (t) async {
    final abertos = <String>[];
    await t.pumpWidget(app(OmniaAcessarOutro(
      controller: TextEditingController(),
      onConectar: () {},
      onAbrir: (c) => abertos.add(c.id),
      recentes: const [
        ComputadorRecente(nome: 'SVC-SERVIDOR', id: '528128463', online: true),
      ],
    )));
    expect(find.text('528 128 463'), findsOneWidget);
    await t.tap(find.text('SVC-SERVIDOR'));
    expect(abertos, ['528128463']);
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
