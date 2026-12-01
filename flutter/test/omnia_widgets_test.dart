import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/intranet_state.dart';
import 'package:flutter_hbb/omnia/palette.dart';
import 'package:flutter_hbb/omnia/widgets/rail.dart';
import 'package:flutter_hbb/omnia/widgets/status_ring.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child: child)),
    );

const items = [
  OmniaRailItem(Icons.home_outlined, 'Início'),
  OmniaRailItem(Icons.computer_outlined, 'Computadores'),
  OmniaRailItem(Icons.folder_outlined, 'Arquivos'),
  OmniaRailItem(Icons.settings_outlined, 'Configurações'),
];

void main() {
  testWidgets('StatusRing desenha', (tester) async {
    await tester.pumpWidget(host(const StatusRing(
        dots: [DotState.ok, DotState.warn, DotState.idle])));
    expect(
        find.descendant(
            of: find.byType(StatusRing), matching: find.byType(CustomPaint)),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('shouldRepaint só quando os pontos mudam', () {
    StatusRingPainter painter(List<DotState> dots) => StatusRingPainter(
          dots: dots,
          ring: Colors.black,
          cutout: Colors.white,
          colors: const [Colors.green, Colors.orange, Colors.red, Colors.grey],
        );
    final a = painter(const [DotState.ok, DotState.ok, DotState.ok]);
    final b = painter(const [DotState.ok, DotState.ok, DotState.off]);
    final c = painter(const [DotState.ok, DotState.ok, DotState.ok]);
    expect(b.shouldRepaint(a), isTrue);
    expect(c.shouldRepaint(a), isFalse);
  });

  testWidgets('rail compacto em 64 px não transborda', (tester) async {
    await tester.pumpWidget(host(SizedBox(
      width: 64,
      height: 400,
      child: OmniaRail(
          compact: true, items: items, selected: 0, onSelect: (_) {}),
    )));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rail: texto do rodapé sem cor própria fica claro no menu escuro',
      (tester) async {
    await tester.pumpWidget(host(SizedBox(
      width: 196,
      height: 400,
      child: OmniaRail(
          items: items,
          selected: 0,
          onSelect: (_) {},
          footer: const Text('Este computador')),
    )));
    final rich = tester.widget<RichText>(find.descendant(
        of: find.text('Este computador'), matching: find.byType(RichText)));
    expect(rich.text.style?.color, OmniaPalette.light.railText);
  });

  testWidgets('rail: item ativo em branco, os outros em cinza-claro',
      (tester) async {
    await tester.pumpWidget(host(SizedBox(
      width: 196,
      height: 400,
      child: OmniaRail(items: items, selected: 0, onSelect: (_) {}),
    )));
    Color? colorOf(String label) => tester
        .widget<RichText>(find.descendant(
            of: find.text(label), matching: find.byType(RichText)))
        .text
        .style
        ?.color;
    expect(colorOf('Início'), OmniaPalette.light.railTextOn);
    expect(colorOf('Arquivos'), OmniaPalette.light.railText);
  });

  testWidgets('rail chama onSelect', (tester) async {
    int? chosen;
    await tester.pumpWidget(host(SizedBox(
      width: 196,
      height: 400,
      child: OmniaRail(
          items: items, selected: 0, onSelect: (i) => chosen = i),
    )));
    await tester.tap(find.text('Arquivos'));
    expect(chosen, 2);
  });
}
