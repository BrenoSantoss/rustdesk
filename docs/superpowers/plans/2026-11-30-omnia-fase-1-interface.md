# OMNIA, fase 1 (interface nova): plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Trocar a cara do OMNIA, no Windows e no Android, pelo layout A com a paleta 4, sem mudar o que o app faz hoje e sem o Fortes.

**Architecture:**
- O código novo fica em `flutter/lib/omnia/`.
- A lógica sem Flutter fica separada, para dar para testar sem a ponte do Rust:
  - `intranet_state.dart` decide o estado da intranet;
  - `palette.dart` guarda as cores.
- Os widgets usam essa lógica:
  - o anel de status;
  - o cartão do servidor;
  - o menu lateral;
  - as páginas.
- `DesktopHomePage` passa a montar o menu lateral com páginas num `IndexedStack`. A `ConnectionPage` atual vira a página Computadores e continua sendo a única instância dela.

**Tech Stack:** Flutter 3.24.5 (Dart ^3.1), `get`, `provider`, a ponte `bind.*` do RustDesk e a fonte IBM Plex Sans (OFL) embutida.

**Spec:** `docs/superpowers/specs/2026-11-30-omnia-rede-e-interface-design.md`. Esta fase cobre a seção "Interface", "O Fortes sai do app" e o esquema `omnia://` no Android.

## Global Constraints

- **Paleta 4 (claro):**
  - fundo `#F5F7FA`, menu `#FFFFFF`, item ativo `#EEF2F7`;
  - painéis `#FFFFFF`, `#F3F5F9`, linhas `#E1E6EE`;
  - texto `#0B1F3A`, apoio `#5E6B7E`;
  - principal `#0B1F3A` com texto `#FFFFFF`, dourado `#C9A227`, letra da pasta `#E0BD4F`;
  - verde `#17803F`, âmbar `#9A6A00`, vermelho `#B3372F`, inativo `#A4AFBD`.
  - O verde mudou de `#1C8A4C` (o das prévias) para `#17803F`. Sobre branco, `#1C8A4C` dá contraste de 4,39, abaixo do mínimo de 4,5. A alteração já foi anotada no spec.
- **Paleta 3 (escuro):**
  - fundo `#0E1A2B`, menu `#0A1422`, item ativo `#16263D`;
  - painéis `#132338`, `#1A2D46`, linhas `#243A57`;
  - texto `#E7ECF3`, apoio `#8D9CB3`;
  - principal `#C9A227` com texto `#0B1F3A`, dourado `#C9A227`, letra da pasta `#D9B64A`;
  - verde `#3CC47F`, âmbar `#F2B33D`, vermelho `#EF5B5B`, inativo `#4A5B75`.
- **Tema padrão:** claro, mesmo com o Windows em modo escuro. "Escuro" usa a paleta 3. "Sistema" segue o Windows.
- **Fonte:** família `IBMPlexSans`, pesos 400, 500, 600 e 700, embutida em `flutter/assets/fonts/` com a licença `OFL.txt`. Os números usam algarismos tabulares (`FontFeature.tabularFigures()`) no ID e nos horários.
- **Textos da interface:** em português, sem caixa alta, sem pedir desculpas, dizendo o que fazer. Os textos fixos estão em cada tarefa.
- **Pastas:** a padrão passa a ser `Documentos=A:`. O valor antigo `Documentos=A:;Fortes=F:`, se estiver salvo, vira `Documentos=A:`. Uma lista que alguém personalizou fica como está.
- **O que não muda:** o menu e as configurações do RustDesk, a janela de controle remoto e a de arquivos, que só herdam as cores. O crédito ao RustDesk continua na tela "Sobre".
- **Verificação local:** `dart analyze` e `flutter test`, com o Flutter de `C:\Users\Admin\Projetos\_ferramentas\flutter\bin`. O instalador só sai no GitHub Actions, com `push` no branch `omnia`. Por isso há um único `push`, no fim: cada `push` cancela a rodada anterior.

## Review Focus

1. **Pasta de rede desconectada:** quando A: está mapeada mas o servidor sumiu, a checagem da pasta não pode travar a tela. Ela roda fora do quadro, com limite de 2 segundos, e conta como "não conectada". Teste: `snapshot com folder timeout conta como não conectada` (Task 1).
2. **Servidor desligado dentro da empresa:** o OMNIA não distingue esse caso de "fora da empresa", porque o teste é a porta 445 do IP local. A linha de apoio diz isso: "Se você está na empresa, o servidor pode estar desligado." Teste: `fora sem túnel avisa que o servidor pode estar desligado` (Task 1).
3. **Janela estreita:** com a janela pequena, o menu e o conteúdo não podem transbordar. Abaixo de 760 px, o menu mostra só os ícones. Teste: `rail compacto em 64 px não transborda` (Task 3).
4. **Servidor não configurado:** o cartão não pode parecer quebrado, como hoje, com os botões apagados. Ele mostra só "Configurar" como botão principal. Teste: `não configurado mostra só Configurar` (Task 1, campo `primaryAction`).
5. **Quem já tinha o tema salvo:** quem salvou "dark" continua no escuro, agora na paleta 3. Quem nunca escolheu (valor vazio) passa a ver o claro. Teste: `themeModeFromStored` (Task 2).

---

### Task 1: Estado da intranet, sem o Fortes

**Files:**
- Create: `flutter/lib/omnia/intranet_state.dart`
- Modify: `flutter/lib/omnia/intranet.dart`, nas linhas 15-50 (constantes e `sharesText`). Também acrescentar `snapshot()`.
- Test: `flutter/test/omnia_intranet_state_test.dart`

**Interfaces:**
- Produces, em `intranet_state.dart` (só `package:flutter/foundation.dart`, sem `bind`):
  - `enum DotState { ok, warn, off, idle }`
  - `enum IntranetAction { configure, connectFolder, openFolder, none }`
  - `class IntranetCheck { const IntranetCheck(this.state, this.label); final DotState state; final String label; }`
  - `class IntranetSnapshot { const IntranetSnapshot({required bool configured, required bool onLan, required bool tunnelOpen, required bool folderMapped, required bool folderSupported}); }`, com os mesmos nomes como campos `final bool`.
  - `class IntranetView { final List<DotState> dots; final String headline; final DotState tone; final List<IntranetCheck> checks; final IntranetAction primaryAction; }`. Os `dots` têm sempre 3 itens, na ordem servidor, rede e pasta.
  - `IntranetView describeIntranet(IntranetSnapshot s)`
  - `const String kOmniaLegacyShares = 'Documentos=A:;Fortes=F:';`
  - `String normalizeShares(String stored)`
- Produces, em `intranet.dart`:
  - `const String kOmniaDefaultShares = 'Documentos=A:';`
  - `static Future<IntranetSnapshot> Omnia.snapshot()`
  - `static String get Omnia.firstDrive`: a letra da primeira pasta, por exemplo `A:`.

- [ ] **Step 1: Escrever os testes que falham**

Em `flutter/test/omnia_intranet_state_test.dart`:
- `normalizeShares`:
  - `''` → `'Documentos=A:'`;
  - `'Documentos=A:;Fortes=F:'` → `'Documentos=A:'`;
  - `'Documentos=A:;Outra=O:'` → igual;
  - `' Documentos=A: '` → `'Documentos=A:'`.
- `não configurado mostra só Configurar`:
  - `configured:false` dá `dots == [idle, idle, idle]`, `headline == 'Servidor não configurado'`, `primaryAction == IntranetAction.configure`;
  - `checks.single.label == 'Informe o ID e o IP do servidor em Configurar'`.
- `na empresa com pasta`:
  - `configured, onLan, folderSupported, folderMapped` dá `dots == [ok, ok, ok]`, `headline == 'Conectado pela rede da empresa'`, `tone == ok`, `primaryAction == openFolder`;
  - as labels são `['Servidor ligado', 'Você está na empresa', 'Pasta Documentos conectada']`.
- `na empresa sem pasta`: igual ao anterior, com `folderMapped:false`. Dá `dots[2] == warn`, label `'Pasta Documentos não conectada'` e `primaryAction == connectFolder`.
- `fora com túnel`:
  - `onLan:false, tunnelOpen:true, folderMapped:true` dá `headline == 'Conectado pelo túnel seguro'`, `dots == [ok, ok, ok]`;
  - `checks[1].label == 'Fora da empresa, pelo túnel seguro'`.
- `fora sem túnel avisa que o servidor pode estar desligado`:
  - `onLan:false, tunnelOpen:false` dá `headline == 'Fora da empresa'`, `tone == warn`, `dots == [idle, warn, idle]`, `primaryAction == connectFolder`;
  - uma das labels é `'Se você está na empresa, o servidor pode estar desligado'`.
- `Android (folderSupported:false)`: dá `dots[2] == idle`, `checks[2].label == 'Pastas pelo botão Arquivos do servidor'` e `primaryAction == none` quando está configurado.
- `snapshot com folder timeout conta como não conectada`: testa a função pura `Future<bool> folderCheckWithTimeout(Future<bool> check, Duration limit)`, que também fica em `intranet_state.dart`. Um `Completer` que nunca completa, com limite de 50 ms, devolve `false`.

- [ ] **Step 2: Rodar e ver falhar**

Run: `cd flutter && flutter test test/omnia_intranet_state_test.dart`
Expected: FAIL, porque `omnia/intranet_state.dart` não existe.

- [ ] **Step 3: Implementar `intranet_state.dart`**

Implementar `normalizeShares`, `describeIntranet` e `folderCheckWithTimeout(Future<bool> check, Duration limit)` com `check.timeout(limit, onTimeout: () => false)`. Os textos são exatamente os dos testes. O nome da pasta nas labels é sempre "Documentos": não há outra pasta nesta fase.

- [ ] **Step 4: Ligar `intranet.dart`**

- `kOmniaDefaultShares = 'Documentos=A:'`.
- `sharesText` devolve `normalizeShares(_opt(kOmniaShares))`.
- `snapshot()`:
  - `configured = serverId.isNotEmpty && lanIp.isNotEmpty`;
  - `onLan = await isOnCompanyLan()`;
  - `tunnelOpen = await portOpen('127.0.0.1', kOmniaTunnelPort, timeout: 300 ms)`;
  - `folderSupported = Platform.isWindows`;
  - `folderMapped = folderSupported && await folderCheckWithTimeout(Directory('$firstDrive\\').exists(), Duration(seconds: 2))`.
- No diálogo de configurações, o texto de exemplo das pastas passa a ser `Documentos=A:`.

- [ ] **Step 5: Rodar os testes e o analisador**

Run: `flutter test test/omnia_intranet_state_test.dart`. Expected: todos PASS.
Run: `dart analyze lib/omnia`. Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add flutter/lib/omnia/intranet_state.dart flutter/lib/omnia/intranet.dart flutter/test/omnia_intranet_state_test.dart
git commit -m "feat(omnia): estado da intranet testável e pasta padrão só Documentos (sai o Fortes)"
```

### Task 2: Paleta, fonte e tema

**Files:**
- Create: `flutter/lib/omnia/palette.dart`
- Create: `flutter/assets/fonts/IBMPlexSans-Regular.ttf`, `-Medium.ttf`, `-SemiBold.ttf`, `-Bold.ttf` e `OFL.txt`
- Modify: `flutter/pubspec.yaml`, na seção `fonts:` (linha 161)
- Modify: `flutter/lib/common.dart`:
  - `MyTheme`, nas linhas 252-262, 372-470 e 471-577;
  - `getThemeModePreference`, `changeDarkMode` e `themeModeFromString`, nas linhas 579-630;
  - `ColorThemeExtension.light` e `.dark`.
- Modify: `flutter/lib/desktop/widgets/tabbar_widget.dart`, em `TabbarTheme.light` e `.dark` (linha 1471 em diante)
- Test: `flutter/test/omnia_palette_test.dart`

**Interfaces:**
- Produces:
  - `class OmniaPalette { const OmniaPalette({...}); final Color bg, rail, railOn, panel, panel2, line, text, muted, primary, onPrimary, gold, driveText, ok, okSoft, warn, warnSoft, off, idle; static const OmniaPalette light; static const OmniaPalette dark; static OmniaPalette of(BuildContext context); }`. O `of` escolhe por `Theme.of(context).brightness`.
  - `double contrastRatio(Color a, Color b)`, com a fórmula WCAG 2.x.
  - `Color dotColor(DotState s, OmniaPalette p)`: ok → `p.ok`, warn → `p.warn`, off → `p.off`, idle → `p.idle`.
  - `const String kOmniaFont = 'IBMPlexSans';`
  - `ThemeMode themeModeFromStored(String v)`: `'light'` → light, `'dark'` → dark, `'system'` → system, e qualquer outro valor, inclusive `''`, → light.

- [ ] **Step 1: Escrever os testes que falham**

Em `flutter/test/omnia_palette_test.dart`:
- os valores das duas paletas são iguais aos de Global Constraints. Conferir `bg`, `text`, `primary`, `onPrimary`, `gold` e `ok` de cada uma.
- `contrastRatio(Color(0xFFFFFFFF), Color(0xFF000000))` fica entre 20,9 e 21,1.
- Os pares a seguir dão 4,5 ou mais, nas duas paletas: `text`/`bg`, `muted`/`panel`, `onPrimary`/`primary`, `ok`/`panel` e `warn`/`panel`.
- `themeModeFromStored`: `'light'`, `'dark'`, `'system'`, `''` e `'xyz'` dão, nessa ordem, light, dark, system, light e light.
- `dotColor(DotState.ok, OmniaPalette.light) == OmniaPalette.light.ok`.

- [ ] **Step 2: Rodar e ver falhar**

Run: `flutter test test/omnia_palette_test.dart`. Expected: FAIL, porque o arquivo não existe.

- [ ] **Step 3: Implementar `palette.dart`**

`themeModeFromStored` fica neste arquivo, para ser testável sem `bind`.

- [ ] **Step 4: Rodar os testes**

Run: `flutter test test/omnia_palette_test.dart`. Expected: PASS.

- [ ] **Step 5: Embutir a fonte**

**Precisa do OK do Breno para baixar.** O arquivo é `ibm-plex-sans.zip` (9,7 MB), do release oficial da IBM: `https://github.com/IBM/plex/releases/download/%40ibm/plex-sans%401.3.6/ibm-plex-sans.zip`.
1. Baixar para uma pasta vazia na área de rascunho.
2. Copiar só os 4 TTF estáticos e o `LICENSE.txt` (renomeado para `OFL.txt`) para `flutter/assets/fonts/`.
3. Em `pubspec.yaml`, acrescentar:

```yaml
    - family: IBMPlexSans
      fonts:
        - asset: assets/fonts/IBMPlexSans-Regular.ttf
        - asset: assets/fonts/IBMPlexSans-Medium.ttf
          weight: 500
        - asset: assets/fonts/IBMPlexSans-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/IBMPlexSans-Bold.ttf
          weight: 700
```

Se o OK não vier, pular este passo e deixar `fontFamily` de fora. O resto da fase não depende da fonte.

- [ ] **Step 6: Aplicar no `MyTheme`**

1. `accent50` e `accent80` passam a ser o marinho com transparência: `0x770B1F3A` e `0xAA0B1F3A`.
2. Os dois `ThemeData` ganham `fontFamily: kOmniaFont`.
3. `lightTheme` usa `OmniaPalette.light`:
   - `scaffoldBackgroundColor` → `bg`;
   - `dialogBackgroundColor` → `panel`;
   - `cardColor` → `panel2`;
   - `hintColor` → `muted`;
   - `inputDecorationTheme` (desktop) → `fillColor: panel` com `OutlineInputBorder` na cor `line`;
   - textos `titleLarge`, `titleSmall`, `bodySmall` e `bodyMedium` na cor `text`;
   - `ColorScheme.light(primary: primary, secondary: gold, background: rail)`;
   - `elevatedButton` → `primary` com `onPrimary`;
   - `outlinedButton` → `panel`, com texto `text` e borda `line`.
4. `darkTheme`: o mesmo, com `OmniaPalette.dark`.
5. `ColorThemeExtension.light` e `.dark`: `border` e `border2` → `line`, e `highlight` → `railOn`.
6. `TabbarTheme.light` e `.dark`:
   - `selectedTabIconColor` → `primary`;
   - `unSelectedTabIconColor` → `muted`;
   - `selectedTabBackgroundColor` → `panel`.
7. `getThemeModePreference()` devolve `themeModeFromStored(bind.mainGetLocalOption(key: kCommConfKeyTheme))`.
8. `changeDarkMode(ThemeMode.system)` grava `'system'`, e não mais `defaultOptionTheme`. Assim, "Sistema" continua diferente de "nunca escolhido".

- [ ] **Step 7: Analisar**

Run: `dart analyze lib/omnia lib/common.dart lib/desktop/widgets/tabbar_widget.dart`. Expected: nenhum erro novo, só os avisos que já existiam em `common.dart`.

- [ ] **Step 8: Commit**

```bash
git add flutter/lib/omnia/palette.dart flutter/test/omnia_palette_test.dart flutter/lib/common.dart flutter/lib/desktop/widgets/tabbar_widget.dart flutter/pubspec.yaml flutter/assets/fonts
git commit -m "feat(omnia): paleta clara (marinho e dourado) e escura, fonte IBM Plex Sans, tema claro por padrão"
```

### Task 3: Anel de status, menu lateral e cartão do servidor

**Files:**
- Create: `flutter/lib/omnia/widgets/status_ring.dart`
- Create: `flutter/lib/omnia/widgets/rail.dart`
- Create: `flutter/lib/omnia/server_card.dart`
- Modify: `flutter/lib/omnia/intranet.dart`. Remover `OmniaIntranetCard` e `_OmniaIntranetCardState`, nas linhas 278 até o fim. `maybeAutoConnect` continua.
- Test: `flutter/test/omnia_widgets_test.dart`

**Interfaces:**
- Consumes: `DotState`, `describeIntranet` e `IntranetAction` (Task 1); `OmniaPalette` e `dotColor` (Task 2); `Omnia.snapshot()`, `connectFolders`, `disconnectFolders`, `showSettings`, `maybeAutoConnect` e `serverId` (`intranet.dart`).
- Produces:
  - `class StatusRing extends StatelessWidget { const StatusRing({super.key, required this.dots, this.size = 76}); }`
  - `class StatusRingPainter extends CustomPainter { StatusRingPainter({required this.dots, required this.ring, required this.cutout, required this.colors}); }`. A geometria segue a escala de um quadrado de 100:
    - anel de raio 36, com traço 7, na cor `text`;
    - pontos de raio 9, com contorno 4 na cor `panel`, nos ângulos -90°, 30° e 150°;
    - `shouldRepaint` é verdadeiro quando `dots` ou as cores mudam.
  - `class OmniaRailItem { const OmniaRailItem(this.icon, this.label, {this.badge}); final IconData icon; final String label; final String? badge; }`
  - `class OmniaRail extends StatelessWidget { const OmniaRail({super.key, required this.items, required this.selected, required this.onSelect, this.footer, this.compact = false}); }`:
    - largura 196, ou 64 quando `compact`, que mostra só os ícones e o rótulo como `Tooltip`;
    - o item ativo tem fundo `railOn` e uma barra dourada de 3 px à esquerda;
    - o `footer` fica embaixo, com uma linha `line` acima.
  - `class OmniaServerCard extends StatefulWidget { const OmniaServerCard({super.key, this.compact = false}); }`

- [ ] **Step 1: Escrever os testes de widget que falham**

Em `flutter/test/omnia_widgets_test.dart`, com um `MaterialApp(theme: ThemeData(brightness: Brightness.light))`:
- `StatusRing desenha`: `pumpWidget(StatusRing(dots: [DotState.ok, DotState.warn, DotState.idle]))` encontra um `CustomPaint` e nenhuma exceção (`tester.takeException() == null`).
- `shouldRepaint`: um painter com `[ok, ok, ok]` comparado a um com `[ok, ok, off]` dá `true`, e comparado a outro igual dá `false`.
- `rail compacto em 64 px não transborda`: `SizedBox(width: 64, height: 400, child: OmniaRail(compact: true, items: 4 itens, selected: 0, onSelect: (_) {}))` dá `takeException() == null`.
- `rail chama onSelect`: em largura 196, tocar no texto `'Arquivos'` chama `onSelect(2)`, com os itens Início, Computadores, Arquivos e Configurações.

- [ ] **Step 2: Rodar e ver falhar**

Run: `flutter test test/omnia_widgets_test.dart`. Expected: FAIL, porque os arquivos não existem.

- [ ] **Step 3: Implementar `status_ring.dart` e `rail.dart`**

- [ ] **Step 4: Rodar os testes**

Run: `flutter test test/omnia_widgets_test.dart`. Expected: PASS.

- [ ] **Step 5: Implementar `OmniaServerCard` em `server_card.dart`**

- **Atualização:** o cartão chama `Omnia.snapshot()` no `initState`, a cada 15 segundos e depois de cada ação. Ele também chama `Omnia.maybeAutoConnect` no `initState`, como fazia o cartão antigo.
- **Aparência:** usa `describeIntranet`.
  - Painel `panel` com borda `line`, raio 10.
  - À esquerda, `StatusRing(size: compact ? 56 : 76)`.
  - Título `'Servidor da empresa'`, em 600.
  - `headline` na cor da `tone`, com `dotColor`.
  - As `checks` aparecem como linhas com um ponto de 8 px.
  - Uma engrenagem no canto chama `Omnia.showSettings()` e atualiza o cartão.
- **Botões, pela `primaryAction`:**
  - `configure` → botão principal `'Configurar'` (`showSettings`), e mais nenhum;
  - `connectFolder` → principal `'Conectar pasta'` (`connectFolders`);
  - `openFolder` → principal `'Abrir Documentos'`, que roda `Process.start('explorer.exe', ['${Omnia.firstDrive}\\'])`, e o secundário `'Desconectar pasta'`;
  - nos três casos configurados, os secundários `'Ver a tela do servidor'` (`connect(context, Omnia.serverId)`) e `'Arquivos do servidor'` (`isFileTransfer: true`).
  - O botão principal é `ElevatedButton`, e os secundários são `OutlinedButton`.
  - Com `compact`, os botões quebram linha num `Wrap`.
- **Mensagens:** o resultado das ações aparece com `showToast`, como hoje.
- **Saída do cartão antigo:** remover `OmniaIntranetCard` de `intranet.dart`. Os dois usos dele são trocados nas Tasks 4 e 5.

- [ ] **Step 6: Analisar**

Run: `dart analyze lib/omnia`. Expected: `No issues found!` Os únicos erros aceitos nesta etapa são os dos dois usos antigos de `OmniaIntranetCard` fora de `lib/omnia`, que somem nas Tasks 4 e 5.

- [ ] **Step 7: Commit**

```bash
git add flutter/lib/omnia flutter/test/omnia_widgets_test.dart
git commit -m "feat(omnia): anel de status, menu lateral e cartão do servidor com as ações da intranet"
```

### Task 4: Tela inicial do Windows no layout A

**Files:**
- Create:
  - `flutter/lib/omnia/desktop/inicio_page.dart`
  - `flutter/lib/omnia/desktop/arquivos_page.dart`
  - `flutter/lib/omnia/desktop/quick_connect.dart`
- Modify: `flutter/lib/desktop/pages/desktop_home_page.dart`:
  - `build` e `buildLeftPane`, nas linhas 58-179;
  - `buildInstallCard`, nas linhas 595-714.
- Modify: `flutter/lib/desktop/pages/connection_page.dart`:
  - `OnlineStatusWidget`, nas linhas 25-169;
  - `build`, nas linhas 305-328.

**Interfaces:**
- Consumes: `OmniaRail`, `OmniaRailItem`, `OmniaServerCard` e `StatusRing` (Task 3); `OmniaPalette` (Task 2); `connect(context, id, {isFileTransfer})` (`common.dart`); `gFFI.recentPeersModel.peers` (`List<Peer>`, com `alias`, `hostname`, `id` e `online`); `bind.mainLoadRecentPeers()`; `DesktopTabPage.onAddSetting()`; `gFFI.serverModel` (`serverId.text`, `serverPasswd.text`, `approveMode`, `verificationMethod`).
- Produces:
  - `class OmniaInicioPage extends StatelessWidget { const OmniaInicioPage({super.key, required this.banner}); final Widget banner; }`
  - `class OmniaArquivosPage extends StatefulWidget { const OmniaArquivosPage({super.key}); }`
  - `class OmniaQuickConnect extends StatefulWidget { const OmniaQuickConnect({super.key}); }`
  - `OnlineStatusWidget({Key? key, this.onSvcStatusChanged, this.compact = false})`

- [ ] **Step 1: `OmniaQuickConnect`**

- Cartão com o título `'Acessar outro computador'`.
- `TextField` com a dica `'Digite o ID do computador'`. O Enter faz o mesmo que o botão.
- `ElevatedButton` `'Conectar'`, que chama `connect(context, texto sem espaços)`. Com o campo vazio, o botão não faz nada.
- Embaixo, até 3 computadores recentes de `gFFI.recentPeersModel.peers`, numa grade de 3 colunas:
  - o nome é o primeiro que existir entre `alias`, `hostname` e `id`;
  - embaixo do nome, o `id`;
  - um ponto `ok` ou `idle`, conforme `online`;
  - tocar conecta.
- O widget escuta o `recentPeersModel` e chama `bind.mainLoadRecentPeers()` se a lista estiver vazia.

- [ ] **Step 2: `OmniaInicioPage` e `OmniaArquivosPage`**

- **Início:** `ListView` com padding 18. Em ordem: `banner`, `OmniaServerCard()`, um espaço de 14 e `OmniaQuickConnect()`.
- **Arquivos:**
  - um cartão `'Documentos (${Omnia.firstDrive})'` com a situação, vinda de `Omnia.snapshot().folderMapped`: `'Conectada'` em `ok`, ou `'Não conectada'` em `muted`;
  - o botão `'Abrir'` (Explorer) ou `'Conectar pasta'`;
  - um segundo cartão com `'Transferir arquivos com o servidor'` (`connect(context, Omnia.serverId, isFileTransfer: true)`). Com o servidor sem configuração, ele mostra `'Configurar'`.

- [ ] **Step 3: `DesktopHomePage`**

- **`build`:** quando `!isIncomingOnly`, monta:

```text
LayoutBuilder → Row[
  OmniaRail(
    compact: maxWidth < 760,
    items: [Início (Icons.home_outlined), Computadores (Icons.computer_outlined),
            Arquivos (Icons.folder_outlined), Configurações (Icons.settings_outlined)],
    selected: _page, onSelect: _onRail, footer: _railFooter()),
  Expanded(IndexedStack(index: _page, children: [
    OmniaInicioPage(banner: Obx(() => buildHelpCards(stateGlobal.updateUrl.value))),
    ConnectionPage(),
    const OmniaArquivosPage()]))]
```

- O caminho `isIncomingOnly` continua com o `buildLeftPane` antigo.
- **`_onRail(3)`:** chama `DesktopTabPage.onAddSetting()` e não troca `_page`.
- **`_railFooter()`:**
  - `OnlineStatusWidget(compact: true)`;
  - `'Este computador'` em `muted`;
  - o ID em 17/600 com algarismos tabulares, que copia com dois cliques ou um toque e mostra `showToast(translate('Copied'))`;
  - quando `showOneTime` (a mesma regra da linha 295), a linha `'Senha de uso único'`, a senha e o botão de renovar (`bind.mainUpdateTemporaryPassword()`).
  - O rodapé usa `ChangeNotifierProvider.value(gFFI.serverModel)`, como o painel antigo.
  - Com `compact`, o rodapé mostra só o ponto de status.
- **O que sai:** `loadPowered` não é mais chamado na tela inicial.

- [ ] **Step 4: `buildInstallCard` no estilo novo**

- A assinatura não muda.
- Painel `panel`, borda `line`, raio 10, barra dourada de 3 px à esquerda e margem inferior de 14.
- O título vai em 600 na cor `text`, e o conteúdo em `muted`.
- O botão é `ElevatedButton` com `translate(btnText)`.
- O `help`/`link` vira um `TextButton`.
- O fechar é um `IconButton` com `Icons.close`, tamanho 18, na cor `muted`.
- O gradiente rosa sai.

- [ ] **Step 5: `connection_page.dart`**

- No `ConnectionPage.build`:
  - remover `const OmniaIntranetCard()` e `OnlineStatusWidget()`;
  - remover o `import` de `intranet.dart`, se ele ficar sem uso.
- No `OnlineStatusWidget`:
  - remover `setupServerWidget` e `onUsePublicServerGuide`;
  - com `compact`, usar fonte 12, ponto de 8 e margem horizontal 6, sem altura fixa.

- [ ] **Step 6: Analisar**

Run: `dart analyze lib/omnia lib/desktop/pages/desktop_home_page.dart lib/desktop/pages/connection_page.dart`
Expected: sem erros. Os avisos de `deprecated_member_use` que já existiam são aceitos.

- [ ] **Step 7: Commit**

```bash
git add flutter/lib/omnia/desktop flutter/lib/desktop/pages/desktop_home_page.dart flutter/lib/desktop/pages/connection_page.dart
git commit -m "feat(omnia): tela inicial do Windows no layout A (menu lateral, servidor em destaque, acessar outro computador)"
```

### Task 5: Android no layout novo e esquema `omnia://`

**Files:**
- Modify: `flutter/lib/mobile/pages/connection_page.dart`, nas linhas 82-100 (`build`) e onde ficam o `title` e o `icon` da página.
- Modify: `flutter/lib/mobile/pages/home_page.dart`, nas linhas 61-106 (`build`).
- Modify: `flutter/android/app/src/main/AndroidManifest.xml`, na linha 82.

**Interfaces:**
- Consumes: `OmniaServerCard(compact: true)` (Task 3) e `OmniaPalette` (Task 2).

- [ ] **Step 1: Página Conectar vira Início**

- Na `ConnectionPage` mobile, o `title` passa a ser `'Início'` e o `icon` passa a ser `Icon(Icons.home_outlined)`.
- No `build`, a ordem passa a ser `const OmniaServerCard(compact: true)` e depois `_buildRemoteIDTextField()`. O `OmniaIntranetCard` sai.
- O campo de ID ganha o título `'Acessar outro computador'`, em 600.

- [ ] **Step 2: Barra embaixo ou menu lateral, conforme a largura**

No `HomePage.build`:
- Com `MediaQuery.of(context).size.width > 900`, o corpo vira `Row[NavigationRail(...), VerticalDivider(width: 1), Expanded(body)]`, sem `bottomNavigationBar`.
  - Os destinos vêm de `_pages`, com `page.icon` e `page.title`.
  - O `onDestinationSelected` é o mesmo do `onTap` atual. Extrair para `void _select(int index)`, para os dois usarem.
  - `labelType: NavigationRailLabelType.all`.
  - O indicador fica em `railOn`, e o ícone selecionado em `primary`.
- Nas larguras menores, a `BottomNavigationBar` fica como está, com `selectedItemColor: OmniaPalette.of(context).primary` e `unselectedItemColor: muted`.

- [ ] **Step 3: Esquema `omnia://`**

`android:scheme="rustdesk"` → `android:scheme="omnia"`. No Android, `get_uri_prefix()` já devolve `omnia://`, porque `APP_NAME` é forçado em `src/common.rs`.

- [ ] **Step 4: Analisar**

Run: `dart analyze lib/mobile/pages/connection_page.dart lib/mobile/pages/home_page.dart lib/omnia`
Expected: sem erros.
Run: `grep -rn "OmniaIntranetCard" flutter/lib`
Expected: nenhuma saída.

- [ ] **Step 5: Commit**

```bash
git add flutter/lib/mobile/pages/connection_page.dart flutter/lib/mobile/pages/home_page.dart flutter/android/app/src/main/AndroidManifest.xml
git commit -m "feat(omnia): Android no layout novo (Início com o servidor, menu lateral no tablet) e links omnia://"
```

### Task 6: O Fortes sai dos scripts e do guia, e a fase é entregue

**Files** (fora do repositório, em `C:\Users\Admin\Projetos\GuardService`):
- Modify: `scripts-servidor/GuardService-TI/_scripts/2-Instalar-OMNIA.ps1`, em todo trecho que imprime ou grava `Fortes`.
- Modify: `OMNIA-GUIA.md`, nas linhas 8, 18, 19, 23, 28, 52, 56, 64 e 93.
- Modify: `scripts-servidor/GuardService-TI/LEIA-ME.txt`, na linha 18.

- [ ] **Step 1: Tirar o Fortes**

- Nos três arquivos, as pastas passam a ser só `Documentos -> A:`.
- No guia, a frase "As letras A: e F: são sempre as mesmas…" vira "A letra A: é sempre a mesma…".
- A linha da limitação do Fortes (linha 93) sai.

Run: `grep -rn -i "fortes" "C:/Users/Admin/Projetos/GuardService/OMNIA-GUIA.md" "C:/Users/Admin/Projetos/GuardService/scripts-servidor"`
Expected: nenhuma saída.

Run: o parser do PowerShell, `[System.Management.Automation.Language.Parser]::ParseFile(...)`, no `.ps1`. Expected: 0 erros.

- [ ] **Step 2: Conferência final**

Run: `cd flutter && flutter test test/omnia_intranet_state_test.dart test/omnia_palette_test.dart test/omnia_widgets_test.dart`
Expected: todos PASS.

Run: `dart analyze lib/omnia lib/common.dart lib/desktop/pages lib/mobile/pages lib/desktop/widgets/tabbar_widget.dart`
Expected: nenhum erro novo.

- [ ] **Step 3: Push e compilação**

1. `git push origin omnia`, com `GCM_INTERACTIVE=never` e `GIT_TERMINAL_PROMPT=0`. Isso dispara o `omnia-build.yml`.
2. Acompanhar em segundo plano pela API pública (`actions/runs?branch=omnia`) até `completed`.
3. Expected: todos os jobs `success`, inclusive `x86_64-pc-windows-msvc` e `build rustdesk android apk aarch64-linux-android`.
4. Se algum job falhar, ler o log do job e corrigir. Não reenviar sem entender a causa.

- [ ] **Step 4: Conferir o release e entregar**

1. `releases/tags/omnia`: `rustdesk-1.5.3-x86_64.exe` e `rustdesk-1.5.3-aarch64.apk` com `updated_at` depois do push.
2. Baixar o `.exe` para uma pasta vazia na área de rascunho e conferir `VersionInfo.ProductName == 'OMNIA'`.
3. Passar ao Breno os dois links e o roteiro de teste:
   - abrir o app no PC e no tablet;
   - conferir o menu, o cartão do servidor e o "Acessar outro computador";
   - trocar para o tema escuro nas configurações.
