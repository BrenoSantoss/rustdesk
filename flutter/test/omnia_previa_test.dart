// OMNIA: prévia em imagem do Início (claro e escuro), com a fonte de
// verdade (IBM Plex Sans) e os ícones do Material. Sem a variável
// OMNIA_PREVIA, só confere que tudo desenha sem erro; com ela (uma pasta),
// grava inicio-claro.png e inicio-escuro.png lá.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/omnia/erros.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/rede/controlador.dart';
import 'package:flutter_hbb/omnia/rede/modelos.dart';
import 'package:flutter_hbb/omnia/rede/widgets.dart';
import 'package:flutter_hbb/omnia/widgets/acessar.dart';
import 'package:flutter_hbb/omnia/widgets/inicio_layout.dart';
import 'package:flutter_hbb/omnia/widgets/pastas_lista.dart';
import 'package:flutter_hbb/omnia/widgets/rail.dart';
import 'package:flutter_hbb/omnia/widgets/status_hero.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _fontes() async {
  final plex = FontLoader('IBMPlexSans');
  for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    plex.addFont(rootBundle.load('assets/fonts/IBMPlexSans-$f.ttf'));
  }
  await plex.load();
  final raiz = Platform.environment['FLUTTER_ROOT'];
  if (raiz != null) {
    final arq = File(
        '$raiz/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (arq.existsSync()) {
      final icones = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(arq.readAsBytesSync())));
      await icones.load();
    }
  }
}

ThemeData _tema(OmniaPalette p, Brightness b) => ThemeData(
      useMaterial3: false,
      brightness: b,
      fontFamily: 'IBMPlexSans',
      scaffoldBackgroundColor: p.bg,
      focusColor: p.primarySoft,
      colorScheme: b == Brightness.light
          ? ColorScheme.light(primary: p.primary, secondary: p.primary)
          : ColorScheme.dark(primary: p.primary, secondary: p.primary),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.panel,
        isDense: true,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: p.line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: p.line)),
        hintStyle: TextStyle(color: p.muted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: comFoco(
              ElevatedButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.onPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8))),
              p)),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: comFoco(
              OutlinedButton.styleFrom(
                  backgroundColor: p.panel,
                  foregroundColor: p.text,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8))),
              p,
              lado: BorderSide(color: p.line))),
      textButtonTheme: TextButtonThemeData(
          style: comFoco(
              TextButton.styleFrom(
                  foregroundColor: p.primaryText,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8))),
              p)),
    );

Widget _tela(OmniaPalette p, {bool compacto = false}) {
  const view = IntranetView(
    headline: 'Conectado pela rede da empresa',
    tone: DotState.ok,
    checks: [
      IntranetCheck(DotState.ok, 'Servidor ligado'),
      IntranetCheck(DotState.ok, 'Você está na empresa'),
      IntranetCheck(DotState.warn, 'Pastas da rede não conectadas'),
    ],
    primaryAction: IntranetAction.connectFolder,
  );
  return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    OmniaRail(
      items: const [
        OmniaRailItem(Icons.home_outlined, 'Início'),
        OmniaRailItem(Icons.computer_outlined, 'Computadores'),
        OmniaRailItem(Icons.folder_outlined, 'Arquivos'),
        OmniaRailItem(Icons.people_alt_outlined, 'Pessoas'),
        OmniaRailItem(Icons.settings_outlined, 'Configurações'),
      ],
      selected: 0,
      onSelect: (_) {},
      compact: compacto,
      footer: compacto
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Este computador',
                  style: TextStyle(fontSize: 11.5, color: p.railText)),
              Text('528 128 463',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: p.railTextOn,
                      fontFeatures: const [FontFeature.tabularFigures()])),
              const SizedBox(height: 6),
              Text('Acesso master ativo',
                  style: TextStyle(fontSize: 12, color: p.railText)),
            ]),
    ),
    Expanded(
      child: Container(
        color: p.bg,
        child: OmniaInicioLayout(
          situacao: OmniaStatusHero(
            view: view,
            pastas: const [
              PastaNaLista('Documentos', 'Z:', true),
              PastaNaLista('Fortes', 'Y:', true),
              PastaNaLista('Fotos RH', 'X:', false),
            ],
            onConectar: () {},
            onDesconectar: () {},
            onAbrir: (_) {},
          ),
          acessar: OmniaAcessarOutro(
            controller: TextEditingController(),
            onConectar: () {},
            onAbrir: (_) {},
            recentes: const [
              ComputadorRecente(
                  nome: 'SVC-SERVIDOR', id: '528128463', online: true),
              ComputadorRecente(nome: 'RH-02', id: '1416307752', online: true),
              ComputadorRecente(
                  nome: 'Portaria', id: '873004112', online: false),
            ],
          ),
          rede: const RedeCard(
            fase: FaseRede.naRede,
            estado: EstadoAparelho(
                registrado: true,
                redeId: 'r1',
                redeNome: 'Guard Service',
                usuario: 'breno',
                nivel: 'master'),
            masterLogado: true,
            onPessoas: _nada,
            onSairMaster: _nada,
          ),
        ),
      ),
    ),
  ]);
}

void _nada() {}

void main() {
  for (final modo in ['claro', 'escuro', 'estreito']) {
    testWidgets('prévia do Início ($modo) desenha sem erro', (t) async {
      await t.runAsync(_fontes);
      t.view.physicalSize =
          modo == 'estreito' ? const Size(700, 900) : const Size(1180, 860);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = modo == 'claro' ? OmniaPalette.light : OmniaPalette.dark;
      final b = modo == 'claro' ? Brightness.light : Brightness.dark;
      final chave = GlobalKey();
      await t.pumpWidget(RepaintBoundary(
        key: chave,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _tema(p, b),
          home: Scaffold(body: _tela(p, compacto: modo == 'estreito')),
        ),
      ));
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.text('Conectado pela rede da empresa'), findsOneWidget);

      final pasta = Platform.environment['OMNIA_PREVIA'];
      if (pasta == null || pasta.isEmpty) return;
      final png = await t.runAsync(() async {
        final borda =
            chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await borda.toImage(pixelRatio: 1);
        final dados = await img.toByteData(format: ui.ImageByteFormat.png);
        return dados!.buffer.asUint8List();
      });
      File('$pasta/inicio-$modo.png').writeAsBytesSync(png!);
    });
  }

  // Celular fora da empresa com o servidor desligado: o cartão diz o que
  // houve, e o botão Arquivos do servidor avisa em vez de abrir um erro.
  testWidgets('prévia do celular com o servidor desligado', (t) async {
    await t.runAsync(_fontes);
    t.view.physicalSize = const Size(412, 520);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final p = OmniaPalette.light;
    final view = describeIntranet(const IntranetSnapshot(
      configured: true,
      onLan: false,
      tunnelOpen: false,
      folderMapped: false,
      folderSupported: false,
      inNetwork: true,
      serverOnline: false,
    ));
    final chave = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: chave,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _tema(p, Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(OmniaUi.s4),
              decoration: OmniaUi.cartao(p),
              child: OmniaStatusHero(
                view: view,
                compact: true,
                mensagem: kErroServidorDesligado,
                erro: true,
                extras: [
                  OutlinedButton.icon(
                    onPressed: _nada,
                    icon: const Icon(Icons.folder_shared_outlined, size: 18),
                    label: const Text('Arquivos do servidor'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.text('Servidor desligado ou sem internet'), findsOneWidget);

    final pasta = Platform.environment['OMNIA_PREVIA'];
    if (pasta == null || pasta.isEmpty) return;
    final png = await t.runAsync(() async {
      final borda =
          chave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await borda.toImage(pixelRatio: 2);
      final dados = await img.toByteData(format: ui.ImageByteFormat.png);
      return dados!.buffer.asUint8List();
    });
    File('$pasta/celular-servidor-desligado.png').writeAsBytesSync(png!);
  });
}
