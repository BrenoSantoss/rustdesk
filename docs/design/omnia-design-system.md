# OMNIA — design system

Intenção, numa frase: o OMNIA é o balcão de conexão da empresa, e cada tela
precisa responder primeiro "estou ligado à empresa?" e depois levar a pessoa
às pastas ou a outro computador, sem termos técnicos e sem ruído.

Fonte da verdade no código: `flutter/lib/omnia/palette.dart` (cores e
`OmniaUi`) e o tema em `flutter/lib/common.dart` (`MyTheme.lightTheme` /
`darkTheme`). Este guia diz como usar; se um valor aqui e no código
divergirem, vale o código e este arquivo é corrigido.

## 1. Contexto e objetivos

- **Quem usa:** funcionários do escritório (não técnicos) e o master de TI.
  O tema escuro é o mais usado pelo master.
- **Trabalho principal de cada tela:**
  - Início: situação da empresa, pastas, acessar outro computador.
  - Arquivos: as pastas da empresa e a transferência com o servidor.
  - Pessoas e computadores (só master): acessar, convidar, ajustar.
- **Objetivos mensuráveis:** WCAG 2.2 AA em todas as cores (testado), alvo de
  clique de 44 px, nenhuma tela com mais de um botão cheio por área.

## 2. Tokens e fundamentos

### Cor (`OmniaPalette.light` / `.dark`)

Paleta "ardósia e cobalto" (02/12/2026): superfícies neutras em cinza
ardósia e um único azul cobalto de destaque.

| Token | Claro | Escuro | Uso |
|---|---|---|---|
| `bg` | `#F6F7F9` | `#0E1116` | fundo das páginas |
| `panel` | `#FFFFFF` | `#151A22` | cartões, campos, unidades |
| `panel2` | `#F2F4F7` | `#1C222C` | hover, fundo de lista, desabilitado |
| `line` | `#E4E7EC` | `#272F3B` | bordas e linhas finas |
| `text` | `#101828` | `#E6E9EE` | texto principal, anel do logo |
| `muted` | `#536175` | `#98A2B3` | texto de apoio |
| `primary` | `#2457D6` | `#3567E0` | fundo do botão cheio (texto `onPrimary`) |
| `primaryText` | `#2457D6` | `#8AB0FF` | azul como texto: links, botão de texto |
| `primarySoft` | `#EBF0FC` | `#1B2A47` | selecionado, letra da unidade ligada |
| `focus` | `#2457D6` | `#8AB0FF` | anel de foco do teclado |
| `ok` / `warn` / `off` | `#15803D` / `#946200` / `#B42318` | `#3FBF7F` / `#E9B949` / `#F06A6A` | situação: certo, atenção, erro |
| `idle` | `#868FA0` | `#6B7686` | ponto neutro (sem informação) |
| `rail*` | `#EEF1F5` e família (claro) | `#0A0C10` e família (grafite) | menu lateral, com linha fina à direita |

Logo (`flutter/lib/omnia/widgets/logo.dart`): o anel com três pontos em
branco sobre cobalto `#2457D6`, cantos 112/512. Os ícones do Windows, do
instalador e do Android saem dela por
`OMNIA_LOGO=<raiz> flutter test test/omnia_logo_test.dart`.

- **Deve:** usar sempre `OmniaPalette.of(context).<token>`.
- **Não deve:** escrever `Color(0x…)` ou `Colors.*` fora de `palette.dart`.
  Ex.: `color: Colors.grey` num texto de apoio → `p.muted`.
- **Deve:** usar `primaryText` (e não `primary`) para azul em texto. No
  escuro nenhum azul passa 4,5:1 com texto branco e sobre o cartão ao mesmo
  tempo; por isso são dois tokens.

### Tipografia (IBM Plex Sans, `kOmniaFont`)

| Papel | Tamanho / peso | Onde | Token |
|---|---|---|---|
| Situação (destaque) | 28 / 600, -0,4 (celular 19) | só o topo do Início | `OmniaStatusHero` |
| Título de página | 20 / 600 | Arquivos, Pessoas | `OmniaUi.tituloPagina` |
| Título de seção | 15 / 600 | seções e cartões | `OmniaUi.titulo` |
| Corpo | 13,5 / 400 (500 em nomes) | linhas, mensagens | `OmniaUi.corpo` |
| Apoio | 12,5 / 400, `muted` | legendas, situação | `OmniaUi.apoio` |
| Mínimo | 12 | selos | — |

- **Deve:** IDs com algarismos de mesma largura
  (`FontFeature.tabularFigures()`) e agrupados por `idAgrupado`/`formatID`
  (`528 128 463`).
- **Não deve:** destacar uma palavra só num título (itálico ou cor),
  usar CAIXA ALTA em rótulos ou texto abaixo de 12 px.

### Espaço, cantos e alvo (`OmniaUi`)

- Espaços: `s1 4`, `s2 8`, `s3 12`, `s4 16`, `s5 24`, `s6 32`. Nada fora
  dessa escala (ex.: `14` → `s4`).
- Cantos: `raio 12` (cartões, janelas), `raioPequeno 8` (botões, campos,
  unidades, linhas clicáveis). Elemento dentro de um de 8 usa 6. Selo em
  pílula usa altura ÷ 2.
- Alvo mínimo: `alvoMinimo 44` de altura em tudo que é clicável.
- Largura do conteúdo: 760 px (`kOmniaLarguraConteudo`) no Início e em
  Arquivos, 900 px em Pessoas; alinhado à esquerda; margem `s6`.

## 3. Componentes

Estados exigidos em todo controle: padrão, hover (`panel2`), foco do teclado
(borda 2 px `focus`, por `comFoco`), pressionado, desabilitado (`panel2` +
`muted`) e, quando houver espera, carregando.

### Botões

| Variante | Widget | Quando |
|---|---|---|
| Cheio | `ElevatedButton` | a ação principal da área; **no máximo um por área** |
| Contornado | `OutlinedButton` | ação secundária ao lado da principal |
| Texto | `TextButton` (`primaryText`) | ação leve: Desconectar, Sair do modo master, Cancelar |

- Carregando: o ícone vira um `CircularProgressIndicator` de 16 px, o texto
  vira o gerúndio do mesmo verbo ("Conectar pastas" → "Conectando...") e o
  botão fica desligado.
- **Não deve:** desligar um botão sem dizer por quê; prefira deixar ligado e
  explicar no resultado. Se precisar desligar, ponha um `Tooltip` com o
  motivo (ex.: "Acessar" de um computador sem acesso master).

### Topo de situação (`OmniaStatusHero`)

- Anatomia: anel do logo (120 px; celular 64) → título da situação →
  três pontos com rótulo → unidades → um botão → mensagem.
- O anel é o **único** elemento ousado da tela. Nada de gradiente, sombra
  ou animação solta.
- Os pontos seguem a ordem servidor, rede, pastas; cada rótulo quebra linha
  em janela estreita (nunca vaza).
- Sem engrenagem quando o computador está numa rede (tudo é automático); a
  engrenagem só aparece para configuração manual.

### Unidade (`OmniaUnidade`)

- 176 px de largura, letra 20 / 600 num quadrado de 36 × 40, nome e
  situação.
- Ligada: letra em `primaryText` sobre `primarySoft`, situação em `ok`,
  clicável (abre no Explorador). Desligada: letra `muted`, não clicável.
- Sem letra livre: mostra "–" e a situação com o motivo.

### Seção e lista

- Seção = título + apoio opcional + conteúdo; seções separadas por `s6` e
  uma `Divider` de 1 px `line`. **Não** use cartões iguais empilhados.
- Lista densa (Pessoas, Recentes): linhas de 44 px no mínimo, separadas por
  linha fina; ação principal da linha à direita; o resto no menu "Mais
  opções".
- Vazio: uma frase que diz o que fazer ("Convide pela lista 'Acessar outro
  computador' no Início."), nunca só "Nada aqui".

### Campos e janelas

- Campo: `panel`, borda `line`, foco 2 px `focus`, rótulo dizendo o dado
  ("Senha"), exemplo no hint ("ex.: 528 128 463").
- Janela: título com verbo ou objeto, ações "Cancelar" (contornado) e a
  ação com o nome dela ("Enviar convite", "Salvar"); Enter confirma, Esc
  fecha.
- Erro: em `off`, logo abaixo do campo ou no rodapé da janela, dizendo o que
  houve e o que fazer.

### Responsivo

- Abaixo de 760 px o menu vira só ícones (com `Tooltip`).
- Faixas com botões ao lado do texto empilham os botões abaixo de 680 px.
- Nomes longos: `maxLines: 1` + reticências em linhas e unidades.

## 4. Acessibilidade (critérios testáveis)

| Critério | Como conferir |
|---|---|
| Texto ≥ 4,5:1 e gráficos ≥ 3:1, claro e escuro | `test/omnia_palette_test.dart` |
| Foco visível em todo botão e campo | `comFoco` no tema; navegar com Tab na prévia/app |
| Alvo ≥ 44 px | `OmniaUi.alvoMinimo`; teste "linha clicável ... 44 px" |
| Todo botão só de ícone tem nome | `tooltip:` em `IconButton`/`PopupMenuButton` |
| Linha/unidade clicável tem nome acessível | `Semantics(button: true, label: 'Abrir Documentos (Z:) no Explorador')` |
| Situação não depende só de cor | ponto colorido sempre com rótulo em texto |
| Sem vazamento a 420 e 700 px | testes de componente + prévia "estreito" |
| Teclado | Enter no campo do ID conecta; Esc fecha janelas; ordem do Tab = ordem visual |

## 5. Texto e tom

- Português, frases curtas, verbo primeiro nos botões, sem "por favor" e
  sem "!".
- A mesma ação mantém o nome no fluxo: "Conectar pastas" → "Conectando..."
  → "Pastas conectadas"; "Desativar" → aviso "Usuário desativado".
- Erros dizem o que houve e o que fazer:
  - Bom: "O servidor pediu usuário e senha do Windows."
  - Ruim: "Erro 1326."
- Nomes do usuário, não do sistema: "Pastas da empresa", não "SMB shares";
  "Acesso master", não "permanent password".

## 6. Anti-padrões proibidos

- Cartões idênticos empilhados com a mesma borda e o mesmo canto.
- Mais de um botão cheio na mesma área.
- `Color(0x…)`/`Colors.*` fora de `palette.dart`; tamanhos e espaços fora
  da escala.
- Meta-texto com pontos no meio ("A · B · C"); use vírgulas ou linhas.
- Rótulos em caixa alta, rótulo-sobrancelha acima de cada título, seta "→"
  no fim de botão.
- Animação de entrada em cada seção. Movimento só responde a uma ação
  (abrir, conectar).
- Em teste: `find.byType(ElevatedButton)` para botões com ícone (é uma
  subclasse); use `find.byWidgetPredicate((w) => w is ElevatedButton)`.

### Migração

Feito em 02/12/2026: "Convite enviado", selo "Na rede" e selo do menu
passaram de 11 para 12 px; itens do menu lateral passaram de 38 para 44 px
de altura e de canto 6 para `raioPequeno` 8.

Ainda fora do guia:

| Onde | Hoje | Trocar por |
|---|---|---|
| Telas herdadas do RustDesk (configurações, conexão, janelas de sessão) | `MyTheme` e cores próprias | tokens quando a tela for refeita |

## 7. Checklist de revisão (code review)

Os dois primeiros itens rodam sozinhos em `test/omnia_design_regras_test.dart`
(falha mostrando arquivo e linha).

- [ ] Nenhuma cor crua fora de `palette.dart` (`Colors.transparent` pode).
- [ ] Nenhum texto abaixo de 12 px.
- [ ] Espaços e cantos só de `OmniaUi`.
- [ ] Um botão cheio por área; o resto contornado ou de texto.
- [ ] Todo `IconButton`/`PopupMenuButton` com `tooltip`.
- [ ] Todo clicável com 44 px e `Semantics` quando não for botão padrão.
- [ ] Estados: carregando (gerúndio + spinner), erro (`off` + o que fazer),
  vazio (convite para agir).
- [ ] `flutter test` dos arquivos `test/omnia_*.dart` passando.
- [ ] Prévia gerada e olhada em claro, escuro e estreito:
  `OMNIA_PREVIA=<pasta> flutter test test/omnia_previa_test.dart`.
