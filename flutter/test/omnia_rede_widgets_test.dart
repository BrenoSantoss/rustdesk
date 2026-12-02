import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

const convite = Convite(
    id: 'c1',
    redeNome: 'GS',
    convidadoPor: 'Breno',
    usuario: 'joao',
    compartilhaPastas: false,
    expiraEm: null);

const estadoMaster = EstadoAparelho(
    registrado: true,
    redeId: 'r1',
    redeNome: 'GS',
    usuario: 'breno',
    nivel: 'master');

const membros = [
  Membro(
      id: 'id-breno',
      usuario: 'breno',
      nome: 'Breno',
      nivel: 'master',
      ativo: true),
  Membro(
      id: 'id-joao',
      usuario: 'joao',
      nome: 'João',
      nivel: 'usuario',
      ativo: true),
  Membro(
      id: 'id-ana',
      usuario: 'ana',
      nome: 'Ana',
      nivel: 'usuario',
      ativo: false),
];

const servidor = DispositivoRede(
    id: 'd1',
    rustdeskId: '111',
    apelido: 'Servidor',
    nomeOriginal: 'svc-servidor',
    tipo: 'windows',
    membroId: null,
    membroUsuario: null,
    compartilhaPastas: true,
    vistoEm: null);

void main() {
  group('ConviteBanner', () {
    testWidgets('mostra quem convidou e o usuário, e Aceitar responde true',
        (tester) async {
      Convite? respondido;
      bool? aceitou;
      await tester.pumpWidget(host(ConviteBanner(
        convites: const [convite],
        onResponder: (c, a) {
          respondido = c;
          aceitou = a;
        },
      )));
      expect(
          find.textContaining('Breno convidou este computador para a rede GS'),
          findsOneWidget);
      expect(find.textContaining('entrando como joao'), findsOneWidget);
      await tester.tap(find.text('Aceitar'));
      expect(respondido, convite);
      expect(aceitou, isTrue);
    });

    testWidgets('ocupado desliga os dois botões', (tester) async {
      await tester.pumpWidget(host(ConviteBanner(
          convites: const [convite], onResponder: (_, __) {}, ocupado: true)));
      final aceitar = tester.widget<ElevatedButton>(find.ancestor(
          of: find.text('Aceitar'), matching: find.byType(ElevatedButton)));
      final recusar = tester.widget<OutlinedButton>(find.ancestor(
          of: find.text('Recusar'), matching: find.byType(OutlinedButton)));
      expect(aceitar.onPressed, isNull);
      expect(recusar.onPressed, isNull);
    });

    testWidgets('sem convites não desenha nada', (tester) async {
      await tester.pumpWidget(
          host(ConviteBanner(convites: const [], onResponder: (_, __) {})));
      expect(find.byType(Text), findsNothing);
    });
  });

  group('RedeCard', () {
    testWidgets('naoConfigurado não desenha nada', (tester) async {
      await tester.pumpWidget(host(
          const RedeCard(fase: FaseRede.naoConfigurado, masterLogado: false)));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('semRede mostra Criar rede intranet', (tester) async {
      var criou = false;
      await tester.pumpWidget(host(RedeCard(
          fase: FaseRede.semRede,
          masterLogado: false,
          onCriarRede: () => criou = true)));
      expect(
          find.text(
              'Para entrar numa rede que já existe, peça um convite ao master'),
          findsOneWidget);
      await tester.tap(find.text('Criar rede intranet'));
      expect(criou, isTrue);
    });

    testWidgets('semRede sem callback esconde o botão (Android)',
        (tester) async {
      await tester.pumpWidget(
          host(const RedeCard(fase: FaseRede.semRede, masterLogado: false)));
      expect(find.text('Criar rede intranet'), findsNothing);
    });

    testWidgets('naRede: master sem login vê Entrar como master',
        (tester) async {
      await tester.pumpWidget(host(RedeCard(
          fase: FaseRede.naRede,
          estado: estadoMaster,
          masterLogado: false,
          onEntrarMaster: () {},
          onPessoas: () {},
          onSairMaster: () {})));
      expect(find.text('Rede GS'), findsOneWidget);
      expect(find.text('Você entrou como breno'), findsOneWidget);
      expect(find.text('Entrar como master'), findsOneWidget);
      expect(find.text('Pessoas e computadores'), findsNothing);
    });

    testWidgets('naRede: master logado vê Pessoas e computadores',
        (tester) async {
      var abriu = false;
      await tester.pumpWidget(host(RedeCard(
          fase: FaseRede.naRede,
          estado: estadoMaster,
          masterLogado: true,
          onEntrarMaster: () {},
          onPessoas: () => abriu = true,
          onSairMaster: () {})));
      await tester.tap(find.text('Pessoas e computadores'));
      expect(abriu, isTrue);
      expect(find.text('Sair do modo master'), findsOneWidget);
    });

    testWidgets('naRede sem pessoa', (tester) async {
      await tester.pumpWidget(host(const RedeCard(
          fase: FaseRede.naRede,
          estado:
              EstadoAparelho(registrado: true, redeId: 'r1', redeNome: 'GS'),
          masterLogado: false)));
      expect(find.text('Computador sem pessoa'), findsOneWidget);
    });

    testWidgets('semContato e jaRegistrado', (tester) async {
      await tester.pumpWidget(
          host(const RedeCard(fase: FaseRede.semContato, masterLogado: false)));
      expect(find.text('Sem contato com o cadastro da rede'), findsOneWidget);
      await tester.pumpWidget(host(
          const RedeCard(fase: FaseRede.jaRegistrado, masterLogado: false)));
      expect(find.textContaining('já está registrado com outra chave'),
          findsOneWidget);
    });
  });

  group('ConvidarFormulario', () {
    testWidgets('padrão sem pessoa; escolher joao e enviar', (tester) async {
      String? membro = 'x';
      bool? pastas;
      await tester.pumpWidget(host(ConvidarFormulario(
        nomeComputador: 'PC-01',
        rustdeskId: '222',
        membros: membros,
        onEnviar: (m, p) {
          membro = m;
          pastas = p;
        },
        onCancelar: () {},
      )));
      expect(find.text('Sem pessoa'), findsOneWidget);
      expect(find.text('Ana (ana)'), findsNothing); // inativa não aparece
      // A lista fica aberta: um clique escolhe, sem menu suspenso.
      expect(find.text('João (joao)'), findsOneWidget);
      await tester.tap(find.text('João (joao)'));
      await tester.pump();
      await tester.tap(find.text('Enviar convite'));
      expect(membro, 'id-joao');
      expect(pastas, isFalse);
    });

    testWidgets('com servidor atual, a marca de pastas fica travada',
        (tester) async {
      String? membro = 'x';
      bool? pastas;
      await tester.pumpWidget(host(ConvidarFormulario(
        nomeComputador: 'PC-01',
        rustdeskId: '222',
        membros: membros,
        servidorAtual: servidor,
        onEnviar: (m, p) {
          membro = m;
          pastas = p;
        },
        onCancelar: () {},
      )));
      expect(
          find.text(
              'Hoje quem compartilha é Servidor. Tire a marca dele antes.'),
          findsOneWidget);
      await tester.tap(find.text('Compartilha as pastas da rede'));
      await tester.pump();
      await tester.tap(find.text('Enviar convite'));
      expect(membro, isNull);
      expect(pastas, isFalse);
    });

    testWidgets('marcar pastas sem servidor atual', (tester) async {
      bool? pastas;
      await tester.pumpWidget(host(ConvidarFormulario(
        nomeComputador: 'svc-servidor',
        rustdeskId: '111',
        membros: membros,
        onEnviar: (_, p) => pastas = p,
        onCancelar: () {},
      )));
      await tester.tap(find.text('Compartilha as pastas da rede'));
      await tester.pump();
      await tester.tap(find.text('Enviar convite'));
      expect(pastas, isTrue);
    });
  });

  group('EscolhaDeUsuario', () {
    testWidgets('marca o atual e avisa a troca', (tester) async {
      String? escolhido = 'x';
      await tester.pumpWidget(host(EscolhaDeUsuario(
          membros: membros, valor: 'id-joao', onMudar: (v) => escolhido = v)));
      final radios = tester.widgetList<RadioListTile<String?>>(
          find.byType(RadioListTile<String?>));
      expect(radios.map((r) => r.value), [null, 'id-breno', 'id-joao']);
      expect(radios.every((r) => r.groupValue == 'id-joao'), isTrue);
      await tester.tap(find.text('Sem pessoa'));
      expect(escolhido, isNull);
    });
  });

  group('PastasServidorLista', () {
    const pastas = PastasDaRede(
        servidorId: '528128463',
        servidorNome: 'SVC-SERVIDOR',
        ipLan: '192.168.15.10',
        pastas: ['Documentos', 'Fotos RH']);

    testWidgets('lista as pastas e abre a clicada', (tester) async {
      String? aberta;
      await tester.pumpWidget(host(
          PastasServidorLista(pastas: pastas, onAbrir: (p) => aberta = p)));
      expect(
          find.text('Pastas compartilhadas por SVC-SERVIDOR'), findsOneWidget);
      await tester.tap(find.text('Fotos RH'));
      expect(aberta, 'Fotos RH');
    });

    testWidgets('sem servidor, sem pastas, buscando e erro', (tester) async {
      await tester
          .pumpWidget(host(PastasServidorLista(pastas: null, onAbrir: (_) {})));
      expect(
          find.textContaining('Nenhum computador da rede compartilha pastas'),
          findsOneWidget);
      await tester.pumpWidget(host(PastasServidorLista(
          pastas: const PastasDaRede(
              servidorId: '1', servidorNome: 'SRV', ipLan: '', pastas: []),
          onAbrir: (_) {})));
      expect(find.textContaining('ainda não publicou'), findsOneWidget);
      await tester.pumpWidget(host(PastasServidorLista(
          pastas: null, carregando: true, onAbrir: (_) {})));
      expect(find.text('Buscando as pastas...'), findsOneWidget);
      await tester.pumpWidget(host(PastasServidorLista(
          pastas: null,
          erro: 'Sem contato com o cadastro da rede.',
          onAbrir: (_) {})));
      expect(find.text('Sem contato com o cadastro da rede.'), findsOneWidget);
    });

    testWidgets('título próprio no servidor', (tester) async {
      await tester.pumpWidget(host(PastasServidorLista(
          pastas: pastas,
          titulo: 'Este computador compartilha as pastas da rede',
          onAbrir: (_) {})));
      expect(find.text('Este computador compartilha as pastas da rede'),
          findsOneWidget);
    });
  });

  testWidgets('SeloNaRede', (tester) async {
    await tester.pumpWidget(host(const SeloNaRede()));
    expect(find.text('Na rede'), findsOneWidget);
  });

  group('EscolhaDeNivel', () {
    testWidgets('três botões na própria janela, sem lista suspensa',
        (tester) async {
      String? escolhido;
      await tester.pumpWidget(host(
          EscolhaDeNivel(valor: 'usuario', onMudar: (v) => escolhido = v)));
      expect(find.text('Master'), findsOneWidget);
      expect(find.text('Técnico'), findsOneWidget);
      expect(find.text('Usuário'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is DropdownButton), findsNothing);
      await tester.tap(find.text('Técnico'));
      expect(escolhido, 'tecnico');
      // Nada abre por cima (a lista suspensa ficava presa na tela).
      expect(find.byType(ModalRoute), findsNothing);
    });

    testWidgets('o escolhido é anunciado como selecionado', (tester) async {
      final h = tester.ensureSemantics();
      await tester
          .pumpWidget(host(EscolhaDeNivel(valor: 'master', onMudar: (_) {})));
      expect(
          tester.getSemantics(find.text('Master')),
          matchesSemantics(
              label: 'Nível Master',
              isButton: true,
              isSelected: true,
              hasTapAction: true,
              hasEnabledState: true,
              isEnabled: true));
      h.dispose();
    });

    testWidgets('desabilitado não muda', (tester) async {
      String? escolhido;
      await tester.pumpWidget(host(EscolhaDeNivel(
          valor: 'usuario', habilitado: false, onMudar: (v) => escolhido = v)));
      await tester.tap(find.text('Master'));
      expect(escolhido, isNull);
    });
  });
}
